(defpackage #:website/components/contact-form
  (:use #:cl
        #:hsx
        #:website/components/icons)
  (:import-from #:website/lib/contact
                #:*topics*
                #:*name-max-length*
                #:*email-max-length*
                #:*subject-max-length*
                #:*message-max-length*
                #:*honeypot-field*)
  (:import-from #:website/components/arrow-link
                #:~arrow-link)
  (:export #:~contact-form
           #:~contact-confirm
           #:~contact-done))
(in-package #:website/components/contact-form)

(defparameter *control-class*
  (clsx "w-full rounded-xl border bg-base px-4 py-3 text-base text-fg"
        "placeholder:text-subtle focus:outline-none focus:border-ink-900"
        "transition-colors duration-200 ease-ui"))

(defparameter *button-class*
  (clsx "inline-flex items-center justify-center gap-2 h-12 rounded-full border px-7"
        "text-base font-bold cursor-pointer active:scale-95"
        "disabled:cursor-not-allowed disabled:opacity-50"))

(defparameter *primary-button-class*
  (clsx *button-class* "border-ink-900 bg-invert text-invert hover:opacity-80"))

(defparameter *secondary-button-class*
  (clsx *button-class* "border-strong bg-base text-fg hover:border-ink-900"))

(defparameter *scroll-into-view*
  "$el.scrollIntoView({ block: 'start', behavior: 'smooth' })")

(defcomp ~step (&key id action scroll children)
  (hsx
   (form
     :id id
     :method "post"
     :action action
     :novalidate t
     :n-scope t
     :n-on-submit.prevent "$submit(e)"
     :n-on-init (and scroll *scroll-into-view*)
     :class (clsx "scroll-mt-24" (and scroll "animate-fade-rise"))
     children)))

(defcomp ~label (&key for required children)
  (hsx
   (label :for for :class "flex items-center gap-3 mb-2 text-sm font-bold text-fg"
     children
     (and required
          (hsx (span :class "eyebrow" "必須"))))))

(defcomp ~error (&key id message)
  (and message
       (hsx
        (p :id id :class "mt-2 text-sm font-bold text-fg"
          message))))

(defun error-id (field)
  (format nil "contact-~a-error" field))

(defun control-class (error)
  (clsx *control-class* (if error "border-ink-900" "border-strong")))

(defun hint-id (field)
  (format nil "contact-~a-hint" field))

(defcomp ~text-field (&key name label type value error maxlength autocomplete
                           optional hint)
  (let ((id (format nil "contact-~a" name)))
    (hsx
     (div
       (~label :for id :required (not optional) label)
       (and hint
            (hsx (p :id (hint-id name) :class "-mt-1 mb-2 text-sm text-muted" hint)))
       (input
         :id id :name name :type type :value value
         :required (not optional) :maxlength maxlength :autocomplete autocomplete
         :aria-invalid (and error "true")
         :aria-describedby (let ((ids (remove nil (list (and hint (hint-id name))
                                                        (and error (error-id name))))))
                             (and ids (format nil "~{~a~^ ~}" ids)))
         :class (control-class error))
       (~error :id (error-id name) :message error)))))

(defcomp ~topic-field (&key value error)
  (hsx
   (fieldset
     :aria-describedby (and error (error-id "topic"))
     (legend :class "flex items-center gap-3 mb-2 text-sm font-bold text-fg"
       "トピック"
       (span :class "eyebrow" "必須"))
     (ul :class "grid gap-2 sm:grid-cols-2"
       (loop
         :for topic :in *topics*
         :for i :from 0 :collect
            (let ((id (format nil "contact-topic-~a" i)))
              (hsx
               (li
                 (label
                   :for id
                   :class (clsx "flex h-full items-center gap-3 rounded-xl border px-4 py-3"
                                "text-sm font-bold text-fg cursor-pointer"
                                "hover:border-ink-900 has-checked:border-ink-900 has-checked:bg-muted"
                                (if error "border-ink-900" "border-strong"))
                   (input
                     :id id :type "radio" :name "topic" :value topic
                     :required t :checked (equal topic value)
                     :class "shrink-0 size-4 accent-ink-900")
                   topic))))))
     (~error :id (error-id "topic") :message error))))

(defcomp ~message-field (&key value error)
  (hsx
   (div
     (~label :for "contact-message" :required t "本文")
     (textarea
       :id "contact-message" :name "message" :rows "8"
       :required t :maxlength *message-max-length*
       :aria-invalid (and error "true")
       :aria-describedby (and error (error-id "message"))
       :class (clsx (control-class error) "resize-y min-h-40 leading-relaxed")
       value)
     (~error :id (error-id "message") :message error))))

(defcomp ~honeypot (&key value)
  (hsx
   (div :aria-hidden "true" :class "absolute -left-[9999px] size-px overflow-hidden"
     (label :for "contact-website" "Website")
     (input
       :id "contact-website" :type "text" :name *honeypot-field* :value value
       :tabindex "-1" :autocomplete "off"
       :data-1p-ignore t :data-lpignore "true" :data-bwignore "true"
       :data-form-type "other"))))

(defcomp ~submit-button (&key formaction primary children)
  (hsx
   (button
     :type "submit"
     :formaction formaction
     :n-bind-disabled "$fetching"
     :class (if primary *primary-button-class* *secondary-button-class*)
     children)))

(defcomp ~contact-form (&key action values errors scroll)
  (hsx
   (~step :id "contact" :action action :scroll scroll
     (p :class "mb-10 sm:mb-14 text-base text-muted"
       "ご相談やご感想などはこちらからお送りください。"
       (br)
       "なお、現在お仕事のご依頼は受け付けておりません。")
     (div :class "relative grid gap-7"
       (~honeypot)
       (~text-field
         :name "name" :label "お名前" :type "text"
         :value (getf values :name) :error (getf errors :name)
         :maxlength *name-max-length* :autocomplete "name")
       (~text-field
         :name "email" :label "メールアドレス" :type "email"
         :value (getf values :email) :error (getf errors :email)
         :maxlength *email-max-length* :autocomplete "email"
         :optional t :hint "返信をご希望の場合はご記入ください。")
       (~topic-field :value (getf values :topic) :error (getf errors :topic))
       (~text-field
         :name "subject" :label "件名" :type "text"
         :value (getf values :subject) :error (getf errors :subject)
         :maxlength *subject-max-length* :autocomplete "off")
       (~message-field :value (getf values :message) :error (getf errors :message))
       (div :class "flex justify-end"
         (~submit-button :primary t
           "確認する"
           (~icon-arrow-right :class "size-4")))))))

(defun or-blank (value)
  (if (uiop:emptyp value)
      (hsx (span :class "text-subtle" "（未記入）"))
      value))

(defcomp ~summary-row (&key label children)
  (hsx
   (div :class "py-5 border-b border-base"
     (dt :class "eyebrow mb-2" label)
     (dd :class "text-base text-fg whitespace-pre-wrap break-words" children))))

(defcomp ~contact-confirm (&key send-action edit-action values failed)
  (hsx
   (~step :id "contact" :action send-action :scroll t
     (p :class "text-base text-muted"
       "以下の内容で送信します。よろしければ「送信する」を押してください。")
     (and failed
          (hsx
           (p :role "alert" :class "mt-6 rounded-xl bg-muted px-4 py-3 text-sm font-bold text-fg"
             "送信に失敗しました。時間をおいて再度お試しください。")))
     (dl :class "mt-6 border-t border-base"
       (~summary-row :label "お名前" (getf values :name))
       (~summary-row :label "メールアドレス" (or-blank (getf values :email)))
       (~summary-row :label "トピック" (getf values :topic))
       (~summary-row :label "件名" (getf values :subject))
       (~summary-row :label "本文" (getf values :message)))
     (loop
       :for (key value) :on values :by #'cddr :collect
          (hsx (input :type "hidden" :name (string-downcase key) :value value)))
     (div :class "mt-8 flex flex-wrap items-center justify-end gap-3"
       (~submit-button :formaction edit-action
         (~icon-arrow-left :class "size-4")
         "修正する")
       (~submit-button :primary t
         "送信する")))))

(defcomp ~contact-done (&key reply)
  (hsx
   (div
     :id "contact"
     :n-scope t
     :n-on-init *scroll-into-view*
     :class "scroll-mt-24 animate-fade-rise"
     (h2 :class "headline text-2xl sm:text-3xl" "送信しました")
     (p :class "mt-4 text-base text-muted"
       (if reply
           "お問い合わせありがとうございます。内容を確認のうえ、折り返しご連絡いたします。"
           "メッセージをありがとうございます。"))
     (div :class "mt-8"
       (~arrow-link :href "/" :direction :back "Back to home")))))
