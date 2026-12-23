(defpackage #:website/pages/contact
  (:use #:cl
        #:hsx
        #:website/lib/http
        #:website/helper)
  (:import-from #:ningle-actions
                #:defaction)
  (:import-from #:website/lib/contact
                #:read-contact
                #:validate-contact
                #:spam-p
                #:submit-contact)
  (:import-from #:website/components/title
                #:~title)
  (:import-from #:website/components/contact-form
                #:~contact-form
                #:~contact-confirm
                #:~contact-done)
  (:export #:@get))
(in-package #:website/pages/contact)

(defparameter *metadata*
  (list :title "contact"))

(defun @get (params)
  (declare (ignore params))
  (set-metadata *metadata*)
  (set-cache :swr)
  (hsx
   (<>
     (~title "Contact")
     (~contact-form :action (confirm-contact)))))

(defun no-store ()
  (set-response-header :cache-control "private, no-store"))

(defun form-with-errors (contact errors)
  (error-action 422 (~contact-form :action (confirm-contact)
                                   :values contact
                                   :errors errors
                                   :scroll t)))

(defun confirmation (contact &key failed)
  (~contact-confirm :send-action (send-contact)
                    :edit-action (edit-contact)
                    :values contact
                    :failed failed))

(defaction confirm-contact :post (params)
  (with-nagi-request
    (no-store)
    (when (spam-p params)
      (return-from confirm-contact (~contact-done :reply t)))
    (let* ((contact (read-contact params))
           (errors (validate-contact contact)))
      (if errors
          (form-with-errors contact errors)
          (confirmation contact)))))

(defaction edit-contact :post (params)
  (with-nagi-request
    (no-store)
    (~contact-form :action (confirm-contact)
                   :values (read-contact params)
                   :scroll t)))

(defaction send-contact :post (params)
  (with-nagi-request
    (no-store)
    (when (spam-p params)
      (return-from send-contact (~contact-done :reply t)))
    (let* ((contact (read-contact params))
           (errors (validate-contact contact)))
      (when errors
        (return-from send-contact (form-with-errors contact errors)))
      (handler-case
          (progn
            (submit-contact contact)
            (~contact-done :reply (not (uiop:emptyp (getf contact :email)))))
        (error (e)
          (format *error-output* "~&[website] contact submit failed: ~a~%" e)
          (finish-output *error-output*)
          (error-action 502 (confirmation contact :failed t)))))))
