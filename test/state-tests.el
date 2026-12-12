;;; state-tests.el --- Polling, state updates and process cleanup  -*- lexical-binding: t; -*-

;;; Commentary:

;; A poll asks every provider and hands each answer to the state update; the
;; update moves the mode-line text; cleanup leaves no tracked process behind.
;; A fetch result is a balance, a parse failure, or a transient error.

;;; Code:

(require 'ert-gwt)
(require 'api-credit)

;; ---------- Polling ----------

(ert-gwt-deftest
  (:given ((fetched nil)
           (updated nil)
           (api-credit--providers
            '((alpha :name "Alpha" :currency "$" :host "alpha" :url "https://a"
                     :parser api-credit--parse-openrouter)
              (beta  :name "Beta"  :currency "$" :host "beta" :url "https://b"
                     :parser api-credit--parse-openrouter)))
           ((symbol-function 'api-credit--fetch)
            (lambda (provider callback)
              (push provider fetched)
              (funcall callback provider :error 'timeout)))
           ((symbol-function 'api-credit--update-state)
            (lambda (provider type val)
              (push (list provider type val) updated)))))
  (:when (api-credit--poll-all))
  (:then (= 2 (length fetched)))
  (:then (= 2 (length updated))))

;; ---------- State update ----------

(ert-gwt-deftest
  (:given ((api-credit-active-providers '(openrouter))
           (api-credit--state (make-hash-table :test 'eq))
           (api-credit--current-index 0)
           (api-credit-mode-string "")
           ((symbol-function 'force-mode-line-update) (lambda (&optional _) nil))))
  (:when (api-credit--update-state 'openrouter :ok 12.34))
  (:then (equal (plist-get (gethash 'openrouter api-credit--state) :balance) 12.34))
  (:then (string-match-p "12\\.34" api-credit-mode-string)))

(ert-gwt-deftest
  (:given ((api-credit-active-providers '(openrouter))
           (api-credit--state (make-hash-table :test 'eq))
           (api-credit--current-index 0)
           (api-credit-mode-string "")
           ((symbol-function 'force-mode-line-update) (lambda (&optional _) nil))))
  (:when (progn (api-credit--update-state 'openrouter :ok 12.34)
                (api-credit--update-state 'openrouter :error 'timeout)))
  (:then (eq (plist-get (gethash 'openrouter api-credit--state) :error) 'timeout))
  (:then (string-match-p "12\\.34~" api-credit-mode-string)))

;; ---------- Process cleanup ----------

(ert-gwt-deftest
  (:given ((api-credit--active-processes (make-hash-table :test 'eq))
           (deleted nil)
           ((symbol-function 'process-live-p) (lambda (_) t))
           ((symbol-function 'delete-process)
            (lambda (proc) (push proc deleted)))))
  (:when (progn
           (puthash 'openrouter (list 'live-proc) api-credit--active-processes)
           (api-credit--cleanup-processes)))
  (:then (= 1 (length deleted)))
  (:then (= 0 (hash-table-count api-credit--active-processes))))

(ert-gwt-deftest
  (:given ((api-credit--active-processes (make-hash-table :test 'eq))
           (deleted nil)
           ((symbol-function 'process-live-p) (lambda (_) nil))
           ((symbol-function 'delete-process)
            (lambda (proc) (push proc deleted)))))
  (:when (progn
           (puthash 'openrouter (list 'dead-proc) api-credit--active-processes)
           (api-credit--cleanup-processes)))
  (:then (null deleted))
  (:then (= 0 (hash-table-count api-credit--active-processes))))

;; ---------- Balance bar: five bands, both edges of each ----------

(ert-gwt-deftest
  (:when nil)
  (:then (equal (api-credit--balance-bar nil) "[   ]"))
  (:then (equal (api-credit--balance-bar 0) "[   ]"))
  (:then (equal (api-credit--balance-bar -3.5) "[   ]"))
  (:then (equal (api-credit--balance-bar 0.01) "[\u25af\u25af\u25af]"))
  (:then (equal (api-credit--balance-bar 1.0) "[\u25af\u25af\u25af]"))
  (:then (equal (api-credit--balance-bar 1.01) "[\u25ae\u25af\u25af]"))
  (:then (equal (api-credit--balance-bar 2.0) "[\u25ae\u25af\u25af]"))
  (:then (equal (api-credit--balance-bar 2.01) "[\u25ae\u25ae\u25af]"))
  (:then (equal (api-credit--balance-bar 10.0) "[\u25ae\u25ae\u25af]"))
  (:then (equal (api-credit--balance-bar 10.01) "[\u25ae\u25ae\u25ae]"))
  (:then (equal (api-credit--balance-bar 99.9) "[\u25ae\u25ae\u25ae]")))

;; ---------- Current index: nil, hit, absent, empty ----------

(ert-gwt-deftest
  (:given ((providers '(openrouter anthropic deepseek))))
  (:when nil)
  (:then (= 0 (api-credit--resolve-current-index nil providers)))
  (:then (= 1 (api-credit--resolve-current-index 'anthropic providers)))
  (:then (= 2 (api-credit--resolve-current-index 'deepseek providers)))
  (:then (= 0 (api-credit--resolve-current-index 'absent providers)))
  (:then (= 0 (api-credit--resolve-current-index 'openrouter nil))))

;; ---------- Fetch results ----------

(ert-gwt-deftest
  (:given ((api-credit--providers '((alpha :name "Alpha" :parser identity)))
           (handled nil)
           (retried nil)
           ((symbol-function 'api-credit--update-state)
            (lambda (sym type val) (push (list sym type val) handled)))
           ((symbol-function 'api-credit--schedule-retry)
            (lambda (sym) (push sym retried)))))
  (:when (api-credit--handle-fetch-result 'alpha :ok 12.34))
  (:then (equal handled '((alpha :ok 12.34))))
  (:then (null retried)))

(ert-gwt-deftest
  (:given ((api-credit--providers '((alpha :name "Alpha" :parser ignore)))
           (handled nil)
           (retried nil)
           ((symbol-function 'api-credit--update-state)
            (lambda (sym type val) (push (list sym type val) handled)))
           ((symbol-function 'api-credit--schedule-retry)
            (lambda (sym) (push sym retried)))))
  (:when (api-credit--handle-fetch-result 'alpha :ok "garbage"))
  (:then (equal handled '((alpha :error parse))))
  (:then (null retried)))

(ert-gwt-deftest
  (:given ((api-credit--providers '((alpha :name "Alpha" :parser identity)))
           (handled nil)
           (retried nil)
           ((symbol-function 'api-credit--update-state)
            (lambda (sym type val) (push (list sym type val) handled)))
           ((symbol-function 'api-credit--schedule-retry)
            (lambda (sym) (push sym retried)))))
  (:when (progn (api-credit--handle-fetch-result 'alpha :error 'timeout)
                (api-credit--handle-fetch-result 'alpha :error 'http)
                (api-credit--handle-fetch-result 'alpha :error 'aborted)))
  (:then (equal handled '((alpha :error aborted)
                          (alpha :error http)
                          (alpha :error timeout))))
  ;; One retry scheduled per transient error, each for the provider symbol.
  (:then (equal retried '(alpha alpha))))

(ert-gwt-deftest
  (:given ((api-credit--providers '((alpha :name "Alpha" :parser identity)))
           (handled nil)
           (retried nil)
           ((symbol-function 'api-credit--update-state)
            (lambda (sym type val) (push (list sym type val) handled)))
           ((symbol-function 'api-credit--schedule-retry)
            (lambda (sym) (push sym retried)))))
  (:when (api-credit--handle-fetch-result 'alpha :error 'timeout t))
  (:then (equal handled '((alpha :error timeout))))
  (:then (null retried)))

(provide 'state-tests)

;;; state-tests.el ends here
