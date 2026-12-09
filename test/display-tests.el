;;; display-tests.el --- Balance bar and tooltip  -*- lexical-binding: t; -*-

;;; Commentary:

;; The bar is a three-cell gauge: each cell fills at its own threshold.
;; The stories walk the thresholds from one side to the other, and one
;; covers the tooltip's placeholder before the first balance arrives.

;;; Code:

(require 'ert-gwt)
(require 'api-credit)

;; ---------- Balance bar ----------

(ert-gwt-deftest
  (:given ((bar nil)))
  (:when (setq bar (api-credit--balance-bar nil)))
  (:then (equal bar "[   ]")))

(ert-gwt-deftest
  (:given ((balance 0)
           (bar nil)))
  (:when (setq bar (api-credit--balance-bar balance)))
  (:then (equal bar "[   ]")))

(ert-gwt-deftest
  (:given ((balance -1)
           (bar nil)))
  (:when (setq bar (api-credit--balance-bar balance)))
  (:then (equal bar "[   ]")))

(ert-gwt-deftest
  (:given ((balance 0.5)
           (bar nil)))
  (:when (setq bar (api-credit--balance-bar balance)))
  (:then (equal bar "[▯▯▯]")))

(ert-gwt-deftest
  (:given ((balance 1.0)
           (bar nil)))
  (:when (setq bar (api-credit--balance-bar balance)))
  (:then (equal bar "[▯▯▯]")))

(ert-gwt-deftest
  (:given ((balance 1.1)
           (bar nil)))
  (:when (setq bar (api-credit--balance-bar balance)))
  (:then (equal bar "[▮▯▯]")))

(ert-gwt-deftest
  (:given ((balance 2.0)
           (bar nil)))
  (:when (setq bar (api-credit--balance-bar balance)))
  (:then (equal bar "[▮▯▯]")))

(ert-gwt-deftest
  (:given ((balance 2.1)
           (bar nil)))
  (:when (setq bar (api-credit--balance-bar balance)))
  (:then (equal bar "[▮▮▯]")))

(ert-gwt-deftest
  (:given ((balance 10.0)
           (bar nil)))
  (:when (setq bar (api-credit--balance-bar balance)))
  (:then (equal bar "[▮▮▯]")))

(ert-gwt-deftest
  (:given ((balance 10.1)
           (bar nil)))
  (:when (setq bar (api-credit--balance-bar balance)))
  (:then (equal bar "[▮▮▮]")))

(ert-gwt-deftest
  (:given ((balance 100)
           (bar nil)))
  (:when (setq bar (api-credit--balance-bar balance)))
  (:then (equal bar "[▮▮▮]")))

;; ---------- Tooltip ----------

(ert-gwt-deftest
  (:given ((api-credit-active-providers '(deepseek))
           (api-credit--state (make-hash-table :test 'eq))
           (tooltip nil)))
  (:when (setq tooltip (api-credit--format-tooltip)))
  (:then (string-match-p "deepseek: ¥--" tooltip)))

(provide 'display-tests)

;;; display-tests.el ends here
