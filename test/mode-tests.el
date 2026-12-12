;;; mode-tests.el --- Mode lifecycle and interactive commands  -*- lexical-binding: t; -*-

;;; Commentary:

;; Enabling the mode wires the timer and the first poll; disabling it takes
;; them down.  The commands move the display and say so; the recharge
;; command opens the provider's page or refuses with a reason.

;;; Code:

(require 'ert-gwt)
(require 'api-credit)

;; ---------- Enabling and disabling ----------

(ert-gwt-deftest
  (:given ((api-credit-mode nil)
           (api-credit-active-providers '(openrouter deepseek moonshot))
           (api-credit-default-provider 'deepseek)
           (api-credit--current-index 0)
           (api-credit--timer nil)
           (global-mode-string nil)
           (cleanups 0)
           (polls 0)
           (cancels 0)
           ((symbol-function 'api-credit--cleanup-processes)
            (lambda () (setq cleanups (1+ cleanups))))
           ((symbol-function 'api-credit--poll-all)
            (lambda () (setq polls (1+ polls))))
           ((symbol-function 'run-with-timer)
            (lambda (&rest _) 'api-credit-stub-timer))
           ((symbol-function 'cancel-timer)
            (lambda (_timer) (setq cancels (1+ cancels))))
           ((symbol-function 'force-mode-line-update)
            (lambda (&optional _) nil))))
  (:when (api-credit-mode 1))
  (:then api-credit-mode)
  (:then (= api-credit--current-index 1))
  (:then (= cleanups 1))
  (:then (= polls 1))
  (:then (eq api-credit--timer 'api-credit-stub-timer)))

(ert-gwt-deftest
  (:given ((api-credit-mode t)
           (api-credit-active-providers '(openrouter deepseek moonshot))
           (api-credit--current-index 1)
           (api-credit--timer 'old-timer)
           (global-mode-string nil)
           (cleanups 0)
           (cancels 0)
           ((symbol-function 'api-credit--cleanup-processes)
            (lambda () (setq cleanups (1+ cleanups))))
           ((symbol-function 'cancel-timer)
            (lambda (_timer) (setq cancels (1+ cancels))))
           ((symbol-function 'force-mode-line-update)
            (lambda (&optional _) nil))))
  (:when (api-credit-mode -1))
  (:then (null api-credit-mode))
  (:then (= cleanups 1))
  (:then (= cancels 1)))

(ert-gwt-deftest
  (:given ((api-credit-mode nil)
           (api-credit-active-providers '(openrouter deepseek moonshot))
           (api-credit-default-provider nil)
           (api-credit--current-index 2)
           (global-mode-string nil)
           ((symbol-function 'api-credit--cleanup-processes) (lambda () nil))
           ((symbol-function 'api-credit--poll-all) (lambda () nil))
           ((symbol-function 'run-with-timer) (lambda (&rest _) 'stub-timer))
           ((symbol-function 'cancel-timer) (lambda (_timer) nil))
           ((symbol-function 'force-mode-line-update) (lambda (&optional _) nil))))
  (:when (api-credit--mode-start))
  (:then (= api-credit--current-index 0))
  (:cleanup (when (bound-and-true-p api-credit-mode) (api-credit--mode-stop))))

(ert-gwt-deftest
  (:given ((api-credit-mode t)
           (api-credit-active-providers '(openrouter deepseek moonshot))
           (api-credit--state (make-hash-table :test 'eq))
           (api-credit--current-index 1)
           (api-credit-mode-string "")
           ((symbol-function 'force-mode-line-update)
            (lambda (&optional _) nil))))
  (:when (api-credit--update-mode-string))
  (:then (equal api-credit-mode-string " [   ]¥--(deepseek)")))

(ert-gwt-deftest
  (:given ((providers '(openrouter deepseek moonshot))
           (index nil)))
  (:when (setq index (api-credit--resolve-current-index 'deepseek providers)))
  (:then (equal index 1)))

(ert-gwt-deftest
  (:given ((providers '(openrouter deepseek moonshot))
           (index nil)))
  (:when (setq index (api-credit--resolve-current-index 'moonshot providers)))
  (:then (equal index 2)))

(ert-gwt-deftest
  (:given ((providers '(openrouter deepseek moonshot))
           (index nil)))
  (:when (setq index (api-credit--resolve-current-index 'nowhere providers)))
  (:then (equal index 0)))

(ert-gwt-deftest
  (:given ((providers '(openrouter deepseek moonshot))
           (index nil)))
  (:when (setq index (api-credit--resolve-current-index nil providers)))
  (:then (equal index 0)))

;; ---------- Commands ----------

(ert-gwt-deftest
  (:given ((called 0)
           ((symbol-function 'api-credit--poll-all)
            (lambda () (setq called (1+ called))))))
  (:when (api-credit-refresh))
  (:then (= called 1)))

(ert-gwt-deftest
  (:given ((api-credit-active-providers '(openrouter deepseek moonshot))
           (api-credit--current-index 2)
           (api-credit--state (make-hash-table :test 'eq))
           (api-credit-mode-string "")))
  (:when (api-credit--cycle-provider))
  (:then (= api-credit--current-index 0))
  (:then (string-match-p "openrouter" api-credit-mode-string)))

(ert-gwt-deftest
  (:given ((api-credit-active-providers '(openrouter deepseek))
           (api-credit--current-index 0)
           (api-credit--state (make-hash-table :test 'eq))
           (displayed "")
           ((symbol-function 'message)
            (lambda (fmt &rest args)
              (setq displayed (apply #'format fmt args))))))
  (:when (api-credit-cycle))
  (:then (= api-credit--current-index 1))
  (:then (string-match-p "deepseek" displayed)))

(ert-gwt-deftest
  (:given ((api-credit-active-providers '(openrouter deepseek moonshot))
           (api-credit--current-index 0)
           (api-credit--state (make-hash-table :test 'eq))
           (displayed "")
           ((symbol-function 'message)
            (lambda (fmt &rest args)
              (setq displayed (apply #'format fmt args))))))
  (:when (api-credit-switch-to-provider 'moonshot))
  (:then (= api-credit--current-index 2))
  (:then (string-match-p "moonshot" displayed)))

(ert-gwt-deftest
  (:given ((api-credit-active-providers '(openrouter deepseek moonshot))
           (caught nil)))
  (:when (setq caught (should-error (api-credit-switch-to-provider 'unknown)
                                    :type 'user-error)))
  (:then (eq (car caught) 'user-error)))

(ert-gwt-deftest
  (:given ((api-credit-active-providers '(openrouter))
           (api-credit--state (make-hash-table :test 'eq))
           (displayed "")
           ((symbol-function 'message)
            (lambda (fmt &rest args)
              (setq displayed (apply #'format fmt args))))))
  (:when (progn
           (puthash 'openrouter '(:balance 10.0 :error nil :timestamp 0)
                    api-credit--state)
           (api-credit-status)))
  (:then (string-match-p "openrouter" displayed)))

;; ---------- Recharge ----------

(ert-gwt-deftest
  (:given ((api-credit-active-providers nil)
           (caught nil)))
  (:when (setq caught (should-error (api-credit-recharge-current)
                                    :type 'user-error)))
  (:then (eq (car caught) 'user-error)))

(ert-gwt-deftest
  (:given ((api-credit-active-providers '(fake-provider))
           (api-credit--providers
            '((fake-provider :name "Fake" :currency "$" :host "fake"
                             :url "https://fake")))
           (api-credit--current-index 0)
           (caught nil)))
  (:when (setq caught (should-error (api-credit-recharge-current)
                                    :type 'user-error)))
  (:then (eq (car caught) 'user-error)))

(ert-gwt-deftest
  (:given ((api-credit-active-providers '(openrouter))
           (api-credit--current-index 0)
           (browsed nil)
           (displayed "")
           ((symbol-function 'browse-url)
            (lambda (url) (setq browsed url)))
           ((symbol-function 'message)
            (lambda (fmt &rest args)
              (setq displayed (apply #'format fmt args))))))
  (:when (api-credit-recharge-current))
  (:then (equal browsed "https://openrouter.ai/credits"))
  (:then (string-match-p "Opening recharge" displayed)))

(provide 'mode-tests)

;;; mode-tests.el ends here
