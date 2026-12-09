;;; fetch-tests.el --- Transport routing and callback delivery  -*- lexical-binding: t; -*-

;;; Commentary:

;; Which backend runs, and what reaches the callback: a good response, an
;; HTTP error, a timeout, a connection failure, and malformed JSON.

;;; Code:

(require 'cl-lib)
(require 'ert-gwt)
(require 'api-credit)

;; ---------- Drivers ----------

(defun fetch-tests--run-url-fetch (url-status body)
  "Drive `api-credit--fetch-url' with a mocked `url-retrieve' response.
URL-STATUS is passed to the simulated `url-retrieve' callback; nil means
HTTP success.  BODY holds the raw HTTP response text.

Return the (PROVIDER RESULT-TYPE VALUE) list delivered to the callback."
  (let* ((buf (generate-new-buffer " *fetch-tests-url*"))
         (url-cb nil)
         (result nil))
    (with-current-buffer buf
      (insert body))
    (cl-letf (((symbol-function 'run-with-timer)
               (lambda (&rest _) 'stub-timer))
              ((symbol-function 'cancel-timer) (lambda (_timer) nil))
              ((symbol-function 'url-retrieve)
               (lambda (_url callback)
                 (setq url-cb callback)
                 buf)))
      (api-credit--fetch-url
       'openrouter "https://api.test/balance" "test-key"
       (lambda (_provider type val)
         (setq result (list 'openrouter type val))))
      (when url-cb
        (funcall url-cb url-status)))
    (when (buffer-live-p buf)
      (kill-buffer buf))
    result))

(defun fetch-tests--run-curl-fetch (event exit-code &optional output)
  "Drive `api-credit--fetch-curl' to invoke its callback.
EVENT is the first argument passed to the curl sentinel.  EXIT-CODE is
returned by `process-exit-status'.  OUTPUT is text placed in the
simulated curl output buffer.

Return the (RESULT-TYPE VALUE) list delivered to the callback."
  (let* ((proc (make-symbol "curl-proc"))
         (out-buffer (generate-new-buffer " *fetch-tests-curl-out*"))
         (err-buffer (generate-new-buffer " *fetch-tests-curl-err*"))
         (sentinel nil)
         (seen nil))
    (with-current-buffer out-buffer
      (insert (or output "")))
    (unwind-protect
        (progn
          (cl-letf (((symbol-function 'generate-new-buffer)
                     (lambda (&rest _) out-buffer))
                    ((symbol-function 'make-process)
                     (lambda (&rest args)
                       (setq sentinel (plist-get args :sentinel))
                       proc))
                    ((symbol-function 'process-exit-status)
                     (lambda (_proc) exit-code))
                    ((symbol-function 'process-live-p) (lambda (_proc) nil))
                    ((symbol-function 'delete-process) (lambda (&rest _) nil))
                    ((symbol-function 'kill-buffer) (lambda (&rest _) nil))
                    ((symbol-function 'buffer-live-p) (lambda (&rest _) t))
                    ((symbol-function 'remhash) (lambda (&rest _) nil)))
            (api-credit--fetch-curl
             'openrouter "https://api.test/balance" "test-key"
             (lambda (_provider type val) (setq seen (list type val))))
            (when sentinel
              (funcall sentinel proc event))))
      (when (buffer-live-p out-buffer) (kill-buffer out-buffer))
      (when (buffer-live-p err-buffer) (kill-buffer err-buffer)))
    seen))

;; ---------- Routing ----------

(ert-gwt-deftest
  (:given ((backend-called nil)
           (result nil)
           ((symbol-function 'auth-source-search) (lambda (&rest _) nil))
           ((symbol-function 'api-credit--fetch-curl)
            (lambda (&rest _) (setq backend-called 'curl)))
           ((symbol-function 'api-credit--fetch-url)
            (lambda (&rest _) (setq backend-called 'url)))))
  (:when (api-credit--fetch
          'openrouter
          (lambda (provider type val)
            (setq result (list provider type val)))))
  (:then (null backend-called))
  (:then (equal result '(openrouter :error no-auth))))

(ert-gwt-deftest
  (:given ((curl-called nil)
           (url-called nil)
           (result nil)
           ((symbol-function 'executable-find) (lambda (_cmd) "/usr/bin/curl"))
           ((symbol-function 'auth-source-search)
            (lambda (&rest _) '((:secret "test-key"))))
           ((symbol-function 'api-credit--fetch-curl)
            (lambda (provider url apikey callback)
              (push (list provider url apikey) curl-called)
              (funcall callback provider :error 'timeout)))
           ((symbol-function 'api-credit--fetch-url)
            (lambda (&rest _) (setq url-called t)))))
  (:when (api-credit--fetch
          'openrouter
          (lambda (provider type val)
            (setq result (list provider type val)))))
  (:then (null url-called))
  (:then (= 1 (length curl-called)))
  (:then (eq (car (car curl-called)) 'openrouter))
  (:then (string-suffix-p "/api/v1/credits" (cl-second (car curl-called))))
  (:then (equal (cl-third (car curl-called)) "test-key"))
  (:then (equal result '(openrouter :error timeout))))

(ert-gwt-deftest
  (:given ((curl-called nil)
           (url-called nil)
           (result nil)
           ((symbol-function 'executable-find) (lambda (_cmd) nil))
           ((symbol-function 'auth-source-search)
            (lambda (&rest _) '((:secret "test-key"))))
           ((symbol-function 'api-credit--fetch-curl)
            (lambda (&rest _) (setq curl-called t)))
           ((symbol-function 'api-credit--fetch-url)
            (lambda (provider url apikey callback)
              (push (list provider url apikey) url-called)
              (funcall callback provider :error 'url-failed)))))
  (:when (api-credit--fetch
          'openrouter
          (lambda (provider type val)
            (setq result (list provider type val)))))
  (:then (null curl-called))
  (:then (= 1 (length url-called)))
  (:then (eq (car (car url-called)) 'openrouter))
  (:then (string-suffix-p "/api/v1/credits" (cl-second (car url-called))))
  (:then (equal (cl-third (car url-called)) "test-key"))
  (:then (equal result '(openrouter :error url-failed))))

;; ---------- url.el backend ----------

(ert-gwt-deftest
  (:given ((result nil)))
  (:when (setq result
               (fetch-tests--run-url-fetch
                nil
                (concat "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\n"
                        "\r\n{\"balance\": 2.5}"))))
  (:then (eq (nth 0 result) 'openrouter))
  (:then (eq (nth 1 result) :ok))
  (:then (equal (nth 2 result) '(("balance" . 2.5)))))

(ert-gwt-deftest
  (:given ((result nil)))
  (:when (setq result
               (fetch-tests--run-url-fetch
                nil "HTTP/1.1 401 Unauthorized\r\n\r\n{}")))
  (:then (equal result '(openrouter :error http))))

(ert-gwt-deftest
  (:given ((result nil)))
  (:when (setq result
               (fetch-tests--run-url-fetch
                nil
                (concat "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\n"
                        "\r\n{oops"))))
  (:then (equal result '(openrouter :error json))))

(ert-gwt-deftest
  (:given ((result nil)))
  (:when (setq result (fetch-tests--run-url-fetch '(:error connection-failed) "")))
  (:then (equal result '(openrouter :error url-failed))))

(ert-gwt-deftest
  (:given ((buf (generate-new-buffer " *fetch-tests-timeout*"))
           (timeout-fn nil)
           (result nil)
           ((symbol-function 'run-with-timer)
            (lambda (&rest args)
              (setq timeout-fn (cl-third args))
              'stub-timer))
           ((symbol-function 'cancel-timer) (lambda (_timer) nil))
           ((symbol-function 'url-retrieve) (lambda (&rest _) buf))))
  (:when (progn
           (api-credit--fetch-url
            'openrouter "https://api.test/balance" "test-key"
            (lambda (_provider type val)
              (setq result (list 'openrouter type val))))
           (funcall timeout-fn)))
  (:then (equal result '(openrouter :error timeout)))
  (:cleanup (when (buffer-live-p buf) (kill-buffer buf))))

;; ---------- curl backend ----------

(ert-gwt-deftest
  (:given ((result nil)))
  (:when (setq result (fetch-tests--run-curl-fetch "finished\n" 0 "{\"balance\": 5.5}")))
  (:then (equal result '(:ok (("balance" . 5.5))))))

(ert-gwt-deftest
  (:given ((result nil)))
  (:when (setq result (fetch-tests--run-curl-fetch "finished\n" 1 "ignored")))
  (:then (equal result '(:error http))))

(ert-gwt-deftest
  (:given ((result nil)))
  (:when (setq result (fetch-tests--run-curl-fetch "exited abnormally" 28 "")))
  (:then (equal result '(:error timeout))))

(ert-gwt-deftest
  (:given ((result nil)))
  (:when (setq result (fetch-tests--run-curl-fetch "exited abnormally" 3 "")))
  (:then (equal result '(:error curl-failed))))

(ert-gwt-deftest
  (:given ((result nil)))
  (:when (setq result (fetch-tests--run-curl-fetch "finished\n" 0 "not-json-body")))
  (:then (equal result '(:error json))))

(provide 'fetch-tests)

;;; fetch-tests.el ends here
