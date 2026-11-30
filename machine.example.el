;;; machine.example.el -*- lexical-binding: t; -*-
;; Copy to machine.el, then enable or comment out groups for this computer.
;; This example matches the current work laptop.

(doom! :my
       java                 ; Java and JDTLS
       ;;typescript         ; TypeScript and tsgo
       llm-completion       ; Minuet completions
       ;;mail               ; mu4e mail
       wci                  ; WCI build tools and calendar sync
       claude               ; Claude Code integrations
       org-scheduler        ; Org auto scheduler
       org-journal          ; Org journal
       ;;personal-captures  ; Personal todos, projects, and journal
       ;;music              ; LilyPond support
       ticket-captures      ; Work tickets with scheduling metadata
       daily-captures       ; Work tasks due today
       meeting-captures)    ; Notes for the current agenda meeting
