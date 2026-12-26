(defpackage #:website/lib/startup
  (:use #:cl)
  (:import-from #:dexador
                #:http-request-failed)
  (:import-from #:usocket
                #:socket-listen
                #:socket-close)
  (:export #:check-port-free
           #:wait-for-answer))
(in-package #:website/lib/startup)

(defparameter *answer-seconds* 10)

(defun check-port-free (address port)
  (socket-close (socket-listen address port :reuse-address t)))

(defun answers-p (url seconds)
  (handler-case (progn
                  (dexador:get url :keep-alive nil :proxy nil :connect-timeout nil :read-timeout seconds)
                  t)
    (http-request-failed () t)
    (error () nil)))

(defun wait-for-answer (url)
  (loop
    :with end := (+ (get-internal-real-time) (* *answer-seconds* internal-time-units-per-second))
    :for left := (/ (- end (get-internal-real-time)) internal-time-units-per-second)
    :while (plusp left)
    :thereis (answers-p url left)
    :do (sleep 1/20)))
