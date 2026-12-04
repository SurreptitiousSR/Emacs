;;; class-logbooks.el --- Class logbook captures and agenda links -*- lexical-binding: t -*-

;; Everything about class logbooks lives here: the list of classes, the
;; log entry template, the C-c c capture keys and the two agenda keys.
;; To roll forward a year, edit `my/classes' and nothing else.
;;
;;   C-c c <keys>  Log an entry for that class (keys from `my/classes').
;;   Agenda RET    On a lesson: open its logbook at * LOG.
;;                 Anywhere else: the normal agenda jump.
;;   Agenda k      On a lesson: log an entry for it, timestamped with the
;;                 lesson's date and start time so it sits beside the
;;                 lesson in the agenda. Anywhere else: normal org capture.
;;
;; Needs `my/org-file' and `my-org-capture-map' from org-config.el, so it
;; must be loaded after that file.

(require 'cl-lib)
(require 'seq)

;; Defined by org, which is loaded lazily.
(defvar org-capture-templates)
(defvar org-agenda-mode-map)
(defvar org-overriding-default-time)
(declare-function org-capture "org-capture")
(declare-function org-agenda-capture "org-agenda")
(declare-function org-agenda-goto "org-agenda")
(declare-function org-get-at-bol "org-macs")
(declare-function org-show-subtree "org")
(declare-function calendar-gregorian-from-absolute "calendar")

;; ============================================================
;; CLASSES
;; ============================================================
(defvar my/classes
  ;; KEYS   CLASS         LOGBOOK                AGENDA MATCH
  '(;; Own classes
    ("7 s"  "7S/ScSAL"    "7s.logbook.org"      "7S/")
    ("8 s"  "8S/ScSAL"    "8s.logbook.org"      "8S/")
    ("9 l"  "9L/ScSAL"    "9l.logbook.org"      "9L/")
    ("0"    "10LS/ScSAL"  "10ls.logbook.org"    "10LS/")
    ("1"    "11LS/ScSAL"  "11ls.logbook.org"    "11LS/")
    ;; Reading lessons - one group each, once a fortnight. 7L and 9S are
    ;; each two different groups, so they are keyed on the TEACHER's
    ;; initial and matched on the full code including the teacher. A bare
    ;; "7L/" or "9S/" match would send both groups to the same logbook.
    ("7 m"  "7L/ScMBN"    "7l-mbn.logbook.org"  "7L/ScMBN")
    ("7 r"  "7L/ScRDS"    "7l-rds.logbook.org"  "7L/ScRDS")
    ("8 a"  "8L/ScAES"    "8l.logbook.org"      "8L/")
    ("9 r"  "9S/ScRDS"    "9s-rds.logbook.org"  "9S/ScRDS")
    ("9 h"  "9S/ScHUR"    "9s-hur.logbook.org"  "9S/ScHUR"))
  "One entry per class: (KEYS CLASS LOGBOOK AGENDA-MATCH).
KEYS          Keys typed after C-c c, in `kbd' notation (\"7 s\" = 7 then s).
CLASS         Class code, shown in the org-capture menu.
LOGBOOK       Logbook file in `my/org-directory'; entries go under * LOG.
AGENDA-MATCH  Text that picks out this class on a timetable line in the
              agenda. It must not also appear on another class's line.")

;; ============================================================
;; LOG ENTRY TEMPLATE
;; ============================================================
(defvar my/log-entry-template
  "* LOG ENTRY %T
- Covered :: %?
- Success ::
- Improvement ::
- Next step :: "
  "Capture template for a class log entry.
Keep the heading text \"LOG ENTRY\": the agenda spacing code in init.el
looks for it.")

;; ============================================================
;; CAPTURE TEMPLATES AND KEYS
;; ============================================================
(defun my/class-capture-key (class)
  "Org-capture template key for CLASS, an entry of `my/classes'.
Classes get \"ca\", \"cb\", ... in the order they are listed."
  (string ?c (+ ?a (cl-position class my/classes))))

(defun my/class-capture-templates ()
  "Org-capture templates for every class in `my/classes'."
  (cons '("c" "Class logs")
        (mapcar (lambda (class)
                  (pcase-let ((`(,_keys ,code ,file ,_match) class))
                    `(,(my/class-capture-key class) ,(concat code " log") entry
                      (file+headline ,(my/org-file file) "LOG")
                      ,my/log-entry-template
                      :unnarrowed t :prepend t)))
                my/classes)))

(defun my/install-class-capture-templates ()
  "Put the class log templates into `org-capture-templates'.
Any existing templates whose key starts with \"c\" are replaced, so this
is safe to re-run after editing `my/classes'. Keep the GTD templates in
org-config.el off the \"c\" key."
  (interactive)
  (setq org-capture-templates
        (append (seq-remove (lambda (tpl) (string-prefix-p "c" (car tpl)))
                            org-capture-templates)
                (my/class-capture-templates))))

;; org-capture loads after org, so this always runs after org-config.el
;; has set the GTD templates.
(with-eval-after-load 'org-capture
  (my/install-class-capture-templates))

(defun my/class-log (class)
  "Capture a log entry for CLASS, an entry of `my/classes'."
  (require 'org-capture)
  (org-capture nil (my/class-capture-key class)))

(dolist (class my/classes)
  (define-key my-org-capture-map (kbd (car class))
    (lambda () (interactive) (my/class-log class))))

;; ============================================================
;; AGENDA: RET opens a lesson's logbook, k logs an entry for it
;; ============================================================
(defun my/agenda-line-class ()
  "The `my/classes' entry for the lesson on this agenda line, or nil."
  (let ((line (buffer-substring-no-properties (line-beginning-position)
                                              (line-end-position))))
    (seq-find (lambda (class)
                (string-match-p (regexp-quote (nth 3 class)) line))
              my/classes)))

(defun my/agenda-lesson-time ()
  "Date and start time of the lesson on this agenda line, or nil."
  (let ((day (org-get-at-bol 'day))
        (tod (org-get-at-bol 'time-of-day)))
    (when (and day tod)
      (pcase-let ((`(,month ,dom ,year) (calendar-gregorian-from-absolute day)))
        (encode-time 0 (% tod 100) (/ tod 100) dom month year)))))

(defun my/agenda-goto-or-logbook ()
  "On a timetable lesson, open its logbook. Otherwise, default agenda-goto."
  (interactive)
  (let ((class (my/agenda-line-class)))
    (if class
        (progn
          (find-file (my/org-file (nth 2 class)))
          (goto-char (point-min))
          (when (re-search-forward "^\\* LOG" nil t)
            (beginning-of-line)
            ;; org-fold-show-subtree replaced org-show-subtree in Org 9.6;
            ;; keep both so older Emacs on the thin clients still works.
            (if (fboundp 'org-fold-show-subtree)
                (org-fold-show-subtree)
              (with-no-warnings (org-show-subtree)))
            (recenter 0)))
      (org-agenda-goto))))

(defun my/agenda-capture-or-log (&optional arg)
  "On a timetable lesson, log an entry for it. Otherwise `org-agenda-capture'.
The entry is timestamped with the lesson's date and start time, so you can
log yesterday's lesson from the agenda and it still lands in the right
place. ARG is passed on to `org-agenda-capture'."
  (interactive "P")
  (let ((class (my/agenda-line-class)))
    (if class
        (let ((org-overriding-default-time (my/agenda-lesson-time)))
          (my/class-log class))
      (org-agenda-capture arg))))

(with-eval-after-load 'org-agenda
  (define-key org-agenda-mode-map (kbd "RET") #'my/agenda-goto-or-logbook)
  (define-key org-agenda-mode-map (kbd "k") #'my/agenda-capture-or-log))

(provide 'class-logbooks)
