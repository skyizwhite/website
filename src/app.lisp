(defpackage #:website/app
  (:use #:cl
        #:hsx)
  (:import-from #:ningle
                #:process-response
                #:clear-routing-rules)
  (:import-from #:lack
                #:builder)
  (:import-from #:jonathan
                #:to-json)
  (:import-from #:ningle-actions
                #:actions-app
                #:actions-middleware)
  (:import-from #:ningle-fbr
                #:set-routes)
  (:import-from #:lack-mw
                #:mw-except
                #:accesslog-middleware
                #:recovery-middleware
                #:mount-middleware
                #:static-middleware
                #:trim-trailing-slash-middleware)
  (:import-from #:shun
                #:*bypass*
                #:shun-middleware)
  (:import-from #:website/lib/http
                #:set-response-header)
  (:import-from #:website/lib/env
                #:dev-mode-p)
  (:import-from #:website/lib/asset-cache
                #:asset-cache-middleware)
  (:import-from #:website/document
                #:~document)
  (:import-from #:website/helper
                #:preload-link)
  (:export #:*app*
           #:*page-app*
           #:*api-app*
           #:install-routes))
(in-package #:website/app)

(defmethod process-response :around ((app actions-app) result)
  (set-response-header :content-type "text/html; charset=utf-8")
  (call-next-method app (and result (hsx:render-to-string (hsx result)))))

(setf *bypass* (dev-mode-p))

(defparameter *page-app* (make-instance 'ningle:app))

(defparameter *api-app* (make-instance 'ningle:app))

(defparameter *trial-app* (make-instance 'ningle:app))

(defun install-routes ()
  (let ((places (list (cons *page-app* "pages")
                      (cons *api-app* "api"))))
    (asdf/session:with-asdf-session ()
      (loop
        :for (nil . dir) :in places
        :do (clear-routing-rules *trial-app*)
            (set-routes *trial-app* :system :website :dir dir))
      (loop
        :for (app . dir) :in places
        :do (clear-routing-rules app)
            (set-routes app :system :website :dir dir)))))

(install-routes)

(defmethod process-response :around ((app (eql *page-app*)) result)
  (set-response-header :content-type "text/html; charset=utf-8")
  (set-response-header :link (preload-link))
  (call-next-method app (hsx:render-to-string (hsx (~document result)))))

(defmethod process-response :around ((app (eql *api-app*)) result)
  (set-response-header :content-type "application/json; charset=utf-8")
  (call-next-method app (to-json result)))

(defparameter *app*
  (builder
   (accesslog-middleware)
   (recovery-middleware :dev-mode (dev-mode-p))
   (trim-trailing-slash-middleware)
   (mw-except '("/assets/.*" "/actions/.*" "/api/.*") (shun-middleware))
   (asset-cache-middleware)
   (static-middleware :path "/assets/" :root "assets/")
   (actions-middleware)
   (mount-middleware "/api" *api-app*)
   *page-app*))

*app*
