(defpackage #:website/lib/contact
  (:use #:cl)
  (:import-from #:dexador)
  (:import-from #:koya-core/json
                #:to-json
                #:jobject)
  (:import-from #:website/lib/env
                #:koya-url
                #:koya-space
                #:koya-inquiry-key)
  (:export #:*topics*
           #:*statuses*
           #:*name-max-length*
           #:*email-max-length*
           #:*subject-max-length*
           #:*message-max-length*
           #:*email-pattern*
           #:email-p
           #:read-contact
           #:validate-contact
           #:submit-contact))
(in-package #:website/lib/contact)

(defparameter *topics*
  '("Himagineに関するご相談"
    "コンテンツの訂正・削除のご依頼"
    "ご意見・ご感想"
    "その他"))

(defparameter *statuses*
  '("未確認"
    "対応中"
    ("対応済み" :archived t)
    ("スパム" :archived t)))

(defparameter *name-max-length* 100)
(defparameter *email-max-length* 254)
(defparameter *subject-max-length* 100)
(defparameter *message-max-length* 5000)

(defparameter *email-pattern* "^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$")

(defparameter *whitespace*
  '(#\Space #\Tab #\Newline #\Return #\Page #\Vt #\Ideographic_Space))

(defun whitespace-p (char)
  (member char *whitespace*))

(defun trim (value)
  (string-trim *whitespace* (or value "")))

(defun email-p (value)
  (let ((at (position #\@ value)))
    (and at
         (plusp at)
         (= at (position #\@ value :from-end t))
         (notany #'whitespace-p value)
         (let ((domain (subseq value (1+ at))))
           (loop
             :for i :from 1 :below (1- (length domain))
             :thereis (char= (char domain i) #\.))))))

(defun param (params name)
  (cdr (assoc name params :test #'equal)))

(defun normalize-newlines (value)
  (with-output-to-string (out)
    (loop
      :with length := (length value)
      :for i :from 0 :below length
      :for char := (char value i)
      :do (cond ((char/= char #\Return)
                 (write-char char out))
                ((and (< (1+ i) length) (char= (char value (1+ i)) #\Newline)))
                (t
                 (write-char #\Newline out))))))

(defun read-contact (params)
  (list :name (trim (param params "name"))
        :email (trim (param params "email"))
        :topic (trim (param params "topic"))
        :subject (trim (param params "subject"))
        :message (let ((message (string-right-trim *whitespace*
                                                   (normalize-newlines (or (param params "message") "")))))
                   (if (uiop:emptyp (trim message)) "" message))))

(defun validate-contact (contact)
  (destructuring-bind (&key name email topic subject message) contact
    (append
     (cond ((uiop:emptyp name)
            (list :name "お名前を入力してください。"))
           ((> (length name) *name-max-length*)
            (list :name (format nil "お名前は~a文字以内で入力してください。" *name-max-length*))))
     (cond ((uiop:emptyp email)
            nil)
           ((> (length email) *email-max-length*)
            (list :email (format nil "メールアドレスは~a文字以内で入力してください。" *email-max-length*)))
           ((not (email-p email))
            (list :email "メールアドレスの形式が正しくありません。")))
     (unless (member topic *topics* :test #'string=)
       (list :topic "トピックを選択してください。"))
     (cond ((uiop:emptyp subject)
            (list :subject "件名を入力してください。"))
           ((> (length subject) *subject-max-length*)
            (list :subject (format nil "件名は~a文字以内で入力してください。" *subject-max-length*))))
     (cond ((uiop:emptyp message)
            (list :message "本文を入力してください。"))
           ((> (length message) *message-max-length*)
            (list :message (format nil "本文は~a文字以内で入力してください。" *message-max-length*)))))))

(defun inquiry-url (model)
  (format nil "~a/api/v1/~a/inquiries/~(~a~)"
          (string-right-trim "/" (koya-url)) (koya-space) model))

(defun submit-contact (contact)
  (destructuring-bind (&key name email topic subject message) contact
    (dex:post (inquiry-url 'contact)
              :headers (list (cons "Authorization" (format nil "Bearer ~a" (koya-inquiry-key)))
                             (cons "Content-Type" "application/json")
                             (cons "Accept" "application/json"))
              :content (to-json (jobject "data" (apply #'jobject
                                                       "name" name
                                                       "topic" topic
                                                       "subject" subject
                                                       "message" message
                                                       (and (not (uiop:emptyp email))
                                                            (list "email" email))))))))
