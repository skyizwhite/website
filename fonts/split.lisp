;;;; Split the source woff2 fonts with cn-font-split and emit @font-face CSS.
;;;;
;;;; Usage: just fonts

(ql:quickload '(:cffi :md5) :silent t)

(defpackage #:font-split
  (:use #:cl)
  (:export #:main))
(in-package #:font-split)

(defun project-path (path)
  (merge-pathnames path (uiop:getcwd)))

(defparameter *library* (project-path "bin/libcn-font-split.so"))
(defparameter *source-dir* (project-path "fonts/"))
(defparameter *out-dir* (project-path "assets/fonts/"))
(defparameter *tmp-dir* (project-path "assets/.fonts-tmp/"))
(defparameter *css-dir* (project-path "assets/style/"))
(defparameter *preload-file* (project-path "fonts/preload.txt"))

(defparameter *family* "LINE Seed JP")
(defparameter *sources*
  '(("LINESeedJP-Regular" . 400)
    ("LINESeedJP-Bold" . 700)
    ("LINESeedJP-ExtraBold" . 800)))
(defparameter *preload*
  '((400 . #\あ) (400 . #\A) (700 . #\あ) (700 . #\A) (800 . #\A)))
(defparameter *unsplit*
  (loop :for codepoint :from #x20 :to #x7e :collect codepoint))

;;; Protobuf

(deftype octets () '(simple-array (unsigned-byte 8) (*)))

(defun make-buffer ()
  (make-array 0 :element-type '(unsigned-byte 8) :adjustable t :fill-pointer 0))

(defun finish-buffer (buffer)
  (coerce buffer 'octets))

(defun put-varint (n buffer)
  (loop
    (let ((byte (logand n #x7f)))
      (setf n (ash n -7))
      (when (zerop n)
        (vector-push-extend byte buffer)
        (return))
      (vector-push-extend (logior byte #x80) buffer))))

(defun put-bytes (field octets buffer)
  (put-varint (logior (ash field 3) 2) buffer)
  (put-varint (length octets) buffer)
  (loop :for byte :across octets :do (vector-push-extend byte buffer)))

(defun put-string (field string buffer)
  (put-bytes field (sb-ext:string-to-octets string :external-format :utf-8) buffer))

(defun put-bool (field value buffer)
  (put-varint (ash field 3) buffer)
  (put-varint (if value 1 0) buffer))

(defun decode-message (octets)
  "Return the fields of OCTETS as a list of (field-number . value)."
  (let ((pos 0)
        (fields '()))
    (flet ((read-varint ()
             (loop
               :with n := 0
               :for shift :from 0 :by 7
               :for byte := (aref octets pos)
               :do (incf pos)
                   (setf n (logior n (ash (logand byte #x7f) shift)))
               :when (< byte #x80)
                 :return n)))
      (loop
        :while (< pos (length octets))
        :do (let* ((key (read-varint))
                   (field (ash key -3)))
              (ecase (logand key 7)
                (0 (push (cons field (read-varint)) fields))
                (1 (incf pos 8))
                (2 (let* ((size (read-varint))
                          (end (+ pos size)))
                     (push (cons field (subseq octets pos end)) fields)
                     (setf pos end)))
                (5 (incf pos 4))))))
    (nreverse fields)))

(defun field-value (field fields)
  (cdr (assoc field fields)))

(defun field-values (field fields)
  (loop :for (f . value) :in fields :when (= f field) :collect value))

(defun decode-string (octets)
  (sb-ext:octets-to-string octets :external-format :utf-8))

(defun decode-packed-varints (octets)
  (loop
    :with pos := 0
    :while (< pos (length octets))
    :collect (loop
               :with n := 0
               :for shift :from 0 :by 7
               :for byte := (aref octets pos)
               :do (incf pos)
                   (setf n (logior n (ash (logand byte #x7f) shift)))
               :when (< byte #x80)
                 :return n)))

;;; cn-font-split

(defvar *events*)

(cffi:defcallback on-event :void ((data :pointer) (size :size))
  (let ((octets (make-array size :element-type '(unsigned-byte 8))))
    (dotimes (i size)
      (setf (aref octets i) (cffi:mem-aref data :uint8 i)))
    (push (decode-message octets) *events*)))

(defun read-octets (path)
  (with-open-file (in path :element-type '(unsigned-byte 8))
    (let ((octets (make-array (file-length in) :element-type '(unsigned-byte 8))))
      (read-sequence octets in)
      octets)))

(defun encode-codepoints (codepoints)
  (let ((buffer (make-buffer)))
    (dolist (cp codepoints (finish-buffer buffer))
      (dotimes (i 4)
        (vector-push-extend (ldb (byte 8 (* 8 i)) cp) buffer)))))

(defun input-template (font weight codepoints)
  (let ((css (make-buffer))
        (template (make-buffer)))
    (put-string 1 *family* css)
    (put-string 2 (princ-to-string weight) css)
    (put-string 4 "swap" css)
    (put-bytes 1 font template)
    (put-bytes 5 (finish-buffer css) template)
    (put-bool 13 nil template)
    (put-bool 14 t template)
    (put-bool 22 nil template)
    (when codepoints
      (put-bytes 7 (encode-codepoints codepoints) template)
      (put-bool 8 nil template)
      (put-bool 24 nil template)
      (put-bool 25 nil template))
    (finish-buffer template)))

(defun split-font (font weight &optional codepoints)
  "Split FONT and return an alist of output file name to octets."
  (let ((template (input-template font weight codepoints))
        (*events* '()))
    (cffi:with-pointer-to-vector-data (pointer template)
      (cffi:foreign-funcall "font_split"
                            :pointer pointer
                            :size (length template)
                            :pointer (cffi:callback on-event)
                            :void))
    (loop
      :for event :in (reverse *events*)
      :when (eql 1 (field-value 1 event))
        :collect (cons (decode-string (field-value 2 event))
                       (or (field-value 3 event)
                           (make-array 0 :element-type '(unsigned-byte 8)))))))

(defun subset-chars (reporter)
  "Return a hash table from slice file name to its codepoints."
  (let ((table (make-hash-table :test #'equal)))
    (dolist (detail (field-values 26 (decode-message reporter)) table)
      (let ((fields (decode-message detail)))
        (setf (gethash (decode-string (field-value 6 fields)) table)
              (sort (loop
                      :for value :in (field-values 4 fields)
                      :if (integerp value) :collect value
                      :else :append (decode-packed-varints value))
                    #'<))))))

(defun font-slices (font weight &optional codepoints)
  (let* ((outputs (split-font font weight codepoints))
         (chars (subset-chars (or (cdr (assoc "reporter.bin" outputs :test #'string=))
                                  (error "cn-font-split returned no reporter.bin")))))
    (loop
      :for (name . octets) :in outputs
      :when (uiop:string-suffix-p name ".woff2")
        :collect (list name
                       octets
                       (or (gethash name chars)
                           (error "reporter.bin has no codepoints for ~a" name))))))

(defun merge-unsplit (slices font weight)
  (flet ((unsplit-p (slice)
           (intersection (third slice) *unsplit*)))
    (let* ((codepoints (sort (mapcan (lambda (slice) (copy-list (third slice)))
                                     (remove-if-not #'unsplit-p slices))
                             #'<))
           (merged (font-slices font weight codepoints)))
      (unless (and (= 1 (length merged))
                   (equal codepoints (third (first merged))))
        (error "cn-font-split did not keep the unsplit codepoints in one slice"))
      (append merged (remove-if #'unsplit-p slices)))))

;;; Output

(defun format-range (codepoints)
  (let ((ranges '()))
    (dolist (cp codepoints)
      (if (and ranges (= cp (1+ (cdr (first ranges)))))
          (setf (cdr (first ranges)) cp)
          (push (cons cp cp) ranges)))
    (format nil "~{~a~^,~}"
            (loop
              :for (start . end) :in (nreverse ranges)
              :collect (if (= start end)
                           (format nil "U+~4,'0X" start)
                           (format nil "U+~4,'0X-~4,'0X" start end))))))

(defun font-face (url weight codepoints)
  (format nil "@font-face{font-family:'~a';font-style:normal;font-weight:~d;font-display:swap;src:url(~a) format('woff2');unicode-range:~a}"
          *family* weight url (format-range codepoints)))

(defun write-octets (path octets)
  (with-open-file (out path :direction :output
                            :element-type '(unsigned-byte 8)
                            :if-exists :supersede)
    (write-sequence octets out)))

(defun short-hash (string)
  (format nil "~(~{~2,'0x~}~)" (coerce (subseq (md5:md5sum-string string) 0 4) 'list)))

(defun build (out-dir)
  "Write the slices into OUT-DIR and return the CSS rules and the built slices."
  (let ((rules '())
        (built '()))
    (loop
      :for (stem . weight) :in *sources*
      :for font := (read-octets (merge-pathnames (format nil "~a.woff2" stem) *source-dir*))
      :do (loop
            :for (name octets codepoints) :in (merge-unsplit (font-slices font weight) font weight)
            :do (let* ((file (format nil "~a.~a.woff2" stem (subseq name 0 8)))
                       (url (format nil "/assets/fonts/~a" file)))
                  (write-octets (merge-pathnames file out-dir) octets)
                  (push (list weight codepoints url) built)
                  (push (font-face url weight codepoints) rules))))
    (values (cons "/* generated by fonts/split.lisp; do not edit */" (nreverse rules))
            (nreverse built))))

(defun preload-urls (built)
  (loop
    :for (weight . char) :in *preload*
    :for match := (find-if (lambda (slice)
                             (and (= weight (first slice))
                                  (member (char-code char) (second slice))))
                           built)
    :if match
      :collect (third match)
    :else
      :do (format *error-output* "warning: no ~d slice covers ~c; not preloaded~%" weight char)))

(defun main ()
  (cffi:load-foreign-library *library*)
  (uiop:delete-directory-tree *tmp-dir* :validate t :if-does-not-exist :ignore)
  (ensure-directories-exist *tmp-dir*)
  (multiple-value-bind (rules built)
      (handler-bind ((error (lambda (c)
                              (declare (ignore c))
                              (uiop:delete-directory-tree *tmp-dir* :validate t
                                                                    :if-does-not-exist :ignore))))
        (build *tmp-dir*))
    (let* ((css (format nil "~{~a~%~}" rules))
           (css-file (merge-pathnames (format nil "fonts-~a.css" (short-hash css)) *css-dir*)))
      (uiop:delete-directory-tree *out-dir* :validate t :if-does-not-exist :ignore)
      (rename-file *tmp-dir* *out-dir*)
      (mapc #'delete-file (directory (merge-pathnames "fonts-*.css" *css-dir*)))
      (with-open-file (out css-file :direction :output :if-exists :supersede)
        (write-string css out))
      (with-open-file (out *preload-file* :direction :output :if-exists :supersede)
        (format out "~{~a~%~}" (preload-urls built)))
      (format t "~d slices, ~d KiB total -> ~a~%"
              (length built)
              (round (reduce #'+ (directory (merge-pathnames "*.woff2" *out-dir*))
                             :key (lambda (p) (with-open-file (in p :element-type '(unsigned-byte 8)) (file-length in))))
                     1024)
              (enough-namestring css-file (uiop:getcwd))))))

(main)
