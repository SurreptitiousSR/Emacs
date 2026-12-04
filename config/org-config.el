;;; org-config.el --- Org capture templates and tags -*- lexical-binding: t -*-

;; Helper to build org file paths from my/org-directory
(defun my/org-file (filename)
  "Return full path to FILENAME within `my/org-directory'."
  (expand-file-name filename my/org-directory))

;; ============================================================
;; ORG AGENDA FILES
;; ============================================================
(with-eval-after-load 'org
  (setq org-agenda-files (list my/org-directory)))

;; ============================================================
;; ORG CAPTURE TEMPLATES
;; ============================================================
(with-eval-after-load 'org
  (setq org-capture-templates
        `(("i" "Inbox" entry (file+headline ,(my/org-file "inbox.org") "Inbox")
           "* TODO %?\n%U" :empty-lines 1)
          ("a" "Appointment" entry (file+headline ,(my/org-file "diary.org") "Appointments")
           "* %?\n%^T" :empty-lines 1)
          ("t" "Teaching task" entry (file+headline ,(my/org-file "teaching.org") "Teaching")
           "* TODO %?" :empty-lines 1)
          ("d" "Departmental task" entry (file+headline ,(my/org-file "departmental.org") "Departmental")
           "* TODO %?" :empty-lines 1)
          ("h" "Homework task" entry (file+headline ,(my/org-file "homework.org") "Homework")
           "* TODO %?" :empty-lines 1))))
;; The class logbook templates (ca-cj) are added by class-logbooks.el.

;; ============================================================
;; ORG CAPTURE KEYBINDINGS
;; ============================================================
(define-prefix-command 'my-org-capture-map)
(global-set-key (kbd "C-c c") 'my-org-capture-map)
(define-key my-org-capture-map (kbd "c") 'org-capture)

;; Direct keys for the GTD captures
(define-key my-org-capture-map (kbd "i")
  (lambda () (interactive) (org-capture nil "i")))
(define-key my-org-capture-map (kbd "a")
  (lambda () (interactive) (org-capture nil "a")))
(define-key my-org-capture-map (kbd "t")
  (lambda () (interactive) (org-capture nil "t")))
(define-key my-org-capture-map (kbd "d")
  (lambda () (interactive) (org-capture nil "d")))
(define-key my-org-capture-map (kbd "h")
  (lambda () (interactive) (org-capture nil "h")))

;; Class logbook keys (C-c c 7 s, C-c c 0, ...) are set in class-logbooks.el
;; from the class table there.

;; ============================================================
;; TAGS
;; ============================================================
(setq org-tag-alist '(("departmental" . ?d) ("teaching" . ?t) ("marking" . ?m) ("topics" . ?p) ("reprographics" . ?r)))
