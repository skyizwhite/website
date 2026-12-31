(defpackage #:website
  (:nicknames #:website/main)
  (:use #:cl)
  (:import-from #:clack)
  (:import-from #:website/app
                #:*app*
                #:install-routes)
  (:import-from #:shun
                #:renew-build-id)
  (:import-from #:website/koya
                #:deploy-schema)
  (:import-from #:website/lib/cms
                #:use-koya-space)
  (:import-from #:website/lib/startup
                #:check-port-free
                #:wait-for-answer)
  (:export #:start
           #:stop
           #:reload
           #:main
           #:save-executable))
(in-package #:website)

(defvar *server* nil)

(defun start ()
  (when *server*
    (restart-case (error "Server is already running.")
      (restart-server ()
        :report "Restart the server"
        (stop))))
  (check-port-free "localhost" 3000)
  (use-koya-space)
  (setf *server* (clack:clackup (lambda (env) (funcall *app* env))
                                :server :hunchentoot
                                :address "localhost"
                                :port 3000))
  (unless (wait-for-answer "http://localhost:3000/api/health")
    (stop)
    (error "The server did not answer on localhost:3000."))
  *server*)

(defun stop ()
  (when *server*
    (clack:stop *server*)
    (format t "Server stopped~%")
    (setf *server* nil)))

(defun reload ()
  (ql:quickload :website)
  (install-routes))

(defun serve ()
  (renew-build-id)
  (use-koya-space)
  (clack:clackup *app* :server :woo :address "0.0.0.0" :port 3000 :debug nil :use-thread nil)
  0)

(defun main ()
  (let ((command (second sb-ext:*posix-argv*)))
    (uiop:quit
     (cond ((null command) (serve))
           ((string= command "deploy-schema") (deploy-schema))
           (t (format *error-output* "~&Unknown command: ~a~%" command)
              2)))))

(defun add-woo-handler-nickname ()
  (let ((nicknames (package-nicknames :woo)))
    (unless (member "CLACK/HANDLER/WOO" nicknames :test #'string=)
      (rename-package :woo :woo (cons "CLACK/HANDLER/WOO" nicknames)))))

(defun save-executable (path)
  (setf ironclad::*os-prng-stream* nil)
  (add-woo-handler-nickname)
  (sb-ext:save-lisp-and-die path :executable t :toplevel #'main :save-runtime-options t))
