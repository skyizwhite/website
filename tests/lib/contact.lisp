(defpackage #:website-tests/lib/contact
  (:use #:cl
        #:rove)
  (:import-from #:website/lib/contact
                #:*topics*
                #:*name-max-length*
                #:*subject-max-length*
                #:*message-max-length*
                #:email-p
                #:read-contact
                #:validate-contact))
(in-package #:website-tests/lib/contact)

(defun valid-contact (&rest overrides)
  (let ((contact (list :name "山田 太郎"
                       :email "taro@example.com"
                       :topic (first *topics*)
                       :subject "ご挨拶"
                       :message "こんにちは")))
    (loop :for (key value) :on overrides :by #'cddr
          :do (setf (getf contact key) value))
    contact))

(deftest email-p-test
  (testing "accepts ordinary addresses"
    (ok (email-p "a@example.com"))
    (ok (email-p "first.last+tag@mail.example.co.jp")))
  (testing "refuses malformed addresses"
    (ok (not (email-p "")))
    (ok (not (email-p "example.com")))
    (ok (not (email-p "@example.com")))
    (ok (not (email-p "a@@example.com")))
    (ok (not (email-p "a@example")))
    (ok (not (email-p "a@.com")))
    (ok (not (email-p "a@example.")))
    (ok (not (email-p "a b@example.com")))))

(deftest read-contact-test
  (testing "trims the single-line fields and the message's trailing blank lines"
    (let ((message (format nil "  一行目~%二行目")))
      (ok (equal (list :name "太郎" :email "a@example.com" :topic "その他" :subject "件名" :message message)
                 (read-contact `(("name" . ,(format nil "~c太郎 " #\Ideographic_Space))
                                 ("email" . " a@example.com ")
                                 ("topic" . "その他")
                                 ("subject" . " 件名 ")
                                 ("message" . ,(format nil "~a~%~%" message))))))))
  (testing "missing fields become empty strings"
    (ok (equal '(:name "" :email "" :topic "" :subject "" :message "")
               (read-contact nil))))
  (testing "line breaks in the message become LF"
    (ok (string= (format nil "a~%b~%c~%d")
                 (getf (read-contact `(("message" . ,(format nil "a~c~cb~cc~cd"
                                                             #\Return #\Newline #\Return #\Newline))))
                       :message))))
  (testing "a message of only blanks becomes empty"
    (ok (string= "" (getf (read-contact `(("message" . ,(format nil "  ~%　"))))
                          :message)))))

(deftest validate-contact-test
  (testing "a complete contact has no errors"
    (ok (null (validate-contact (valid-contact)))))
  (testing "every field but the email is required"
    (let ((errors (validate-contact '(:name "" :email "" :topic "" :subject "" :message ""))))
      (ok (getf errors :name))
      (ok (null (getf errors :email)))
      (ok (getf errors :topic))
      (ok (getf errors :subject))
      (ok (getf errors :message))))
  (testing "a contact without an email has no errors"
    (ok (null (validate-contact (valid-contact :email "")))))
  (testing "the topic must be one of the topics"
    (ok (getf (validate-contact (valid-contact :topic "雑談")) :topic)))
  (testing "the email must look like an address"
    (ok (getf (validate-contact (valid-contact :email "taro")) :email)))
  (testing "lengths are limited"
    (ok (null (validate-contact (valid-contact :name (make-string *name-max-length* :initial-element #\a)))))
    (ok (getf (validate-contact (valid-contact :name (make-string (1+ *name-max-length*) :initial-element #\a))) :name))
    (ok (getf (validate-contact (valid-contact :subject (make-string (1+ *subject-max-length*) :initial-element #\a))) :subject))
    (ok (getf (validate-contact (valid-contact :message (make-string (1+ *message-max-length*) :initial-element #\a))) :message))))
