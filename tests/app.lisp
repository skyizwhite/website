(defpackage #:website-tests/app
  (:use #:cl
        #:rove)
  (:import-from #:ningle
                #:route)
  (:import-from #:website/app
                #:*page-app*
                #:*api-app*
                #:install-routes)
  (:import-from #:website/api/health))
(in-package #:website-tests/app)

(defun probe (params)
  (declare (ignore params))
  "probe")

(defun routed ()
  (list (and (route *page-app* "/contact") t)
        (and (route *api-app* "/health") t)))

(deftest a-route-whose-file-is-gone-is-gone-once-the-routes-are-installed-again
  (setf (route *page-app* "/probe-gone") 'probe
        (route *api-app* "/probe-gone") 'probe)
  (install-routes)
  (ok (null (route *page-app* "/probe-gone")) "from the pages")
  (ok (null (route *api-app* "/probe-gone")) "from the API")
  (ok (equal (routed) '(t t)) "and those that have a file are still there"))

(deftest a-route-file-that-does-not-load-leaves-the-routes-as-they-were
  (sb-int:encapsulate 'ningle-fbr/router::load-system 'broken-file
                      (lambda (load name)
                        (if (search "api/health" (string name) :test #'char-equal)
                            (error "It does not load")
                            (funcall load name))))
  (unwind-protect (ok (signals (install-routes)) "installing the routes fails")
    (sb-int:unencapsulate 'ningle-fbr/router::load-system 'broken-file))
  (ok (equal (routed) '(t t)) "and what was served still is"))

(deftest a-route-file-without-its-handler-leaves-the-routes-as-they-were
  (let ((handler (fdefinition 'website/api/health:@get)))
    (fmakunbound 'website/api/health:@get)
    (unwind-protect (ok (signals (install-routes)) "installing the routes fails")
      (setf (fdefinition 'website/api/health:@get) handler)))
  (ok (equal (routed) '(t t)) "and what was served still is"))
