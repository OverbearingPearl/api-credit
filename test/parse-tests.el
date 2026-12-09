;;; parse-tests.el --- Provider response parsing  -*- lexical-binding: t; -*-

;;; Commentary:

;; Each story feeds one documented response shape to the parser that
;; handles it and states the balance it must produce: a top-level field,
;; a `data' object, a `credits'/`usage' pair, and a `balance_infos' vector.

;;; Code:

(require 'ert-gwt)
(require 'api-credit)

;; ---------- JSON ----------

(ert-gwt-deftest
  (:given ((input "{\"balance\": 1.5}")
           (parsed nil)))
  (:when (setq parsed (api-credit--json-parse input)))
  (:then (equal parsed '(("balance" . 1.5)))))

;; ---------- OpenRouter ----------

(ert-gwt-deftest
  (:given ((response '(("balance" . "10.50")))
           (balance nil)))
  (:when (setq balance (api-credit--parse-openrouter response)))
  (:then (equal balance 10.5)))

(ert-gwt-deftest
  (:given ((response '(("data" . (("total_credits" . "100")
                                  ("total_usage" . "40.5")))))
           (balance nil)))
  (:when (setq balance (api-credit--parse-openrouter response)))
  (:then (equal balance 59.5)))

(ert-gwt-deftest
  (:given ((response '(("usage" . (("total_credits" . "200")
                                   ("total_usage" . "75.25")))))
           (balance nil)))
  (:when (setq balance (api-credit--parse-openrouter response)))
  (:then (equal balance 124.75)))

;; ---------- DeepSeek ----------

(ert-gwt-deftest
  (:given ((response '(("balance_infos" .
                        [(("total_balance" . "5.5"))])))
           (balance nil)))
  (:when (setq balance (api-credit--parse-deepseek response)))
  (:then (equal balance 5.5)))

(ert-gwt-deftest
  (:given ((response '(("balance" . "3.25")))
           (balance nil)))
  (:when (setq balance (api-credit--parse-deepseek response)))
  (:then (equal balance 3.25)))

;; ---------- Moonshot ----------

(ert-gwt-deftest
  (:given ((response '(("data" . (("available_balance" . "25.75")))))
           (balance nil)))
  (:when (setq balance (api-credit--parse-moonshot response)))
  (:then (equal balance 25.75)))

(ert-gwt-deftest
  (:given ((response '(("available_balance" . "1.99")))
           (balance nil)))
  (:when (setq balance (api-credit--parse-moonshot response)))
  (:then (equal balance 1.99)))

(ert-gwt-deftest
  (:given ((response '(("balance" . "8.75")))
           (balance nil)))
  (:when (setq balance (api-credit--parse-moonshot response)))
  (:then (equal balance 8.75)))

;; ---------- OfoxAI ----------

(ert-gwt-deftest
  (:given ((json (concat "{\"code\":200,\"message\":\"ok\",\"is_active\":true,"
                         "\"balance\":8.824152014,\"total\":10.0,"
                         "\"used\":1.175847986,\"currency\":\"USD\"}"))
           (balance nil)))
  (:when (setq balance (api-credit--parse-ofoxai
                        (api-credit--json-parse json))))
  (:then (= balance 8.824152014)))

(provide 'parse-tests)

;;; parse-tests.el ends here
