;;; state-tests.el --- Polling, state updates and process cleanup  -*- lexical-binding: t; -*-

;;; Commentary:

;; One poll asks every active provider and hands each answer to the state
;; update; the update moves the mode-line text; cleanup leaves no tracked
;; process behind, live or dead.

;;; Code:

(require 'ert-gwt)
(require 'api-credit)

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

(provide 'state-tests)

;;; state-tests.el ends here
