;; ogre.scm — group-wise rotation of selection contents for Helix.
;;
;; SPDX-License-Identifier: AGPL-3.0-or-later
;; Copyright (C) 2026 Tom Waddington
;;
;; Rotate or reverse the text under the selections, in consecutive groups of
;; `count` selections. The count is the group size, as it is in Kakoune and as
;; it was in Helix before the meaning was changed to a repetition count. The
;; primary selection follows the content it was on.

(require-builtin helix/core/text as text.)
(require "helix/editor.scm")
(require "helix/static.scm")
(require "ogre.hx/src/reorder.scm")

(provide
  rotate-selection-contents-forward
  rotate-selection-contents-backward
  reverse-selection-contents)

(define (current-rope)
  (editor->text (editor->doc-id (editor-focus))))

;; The [from, to) char range of the focused document as a string.
(define (range-text rope from to)
  (text.rope->string (text.rope->slice rope from to)))

;; A range is backwards when its anchor sits past its head. from and to are min
;; and max, so the direction has to be carried separately to be put back.
(define (range-reversed? r) (> (range-anchor r) (range-head r)))

(define (edit-from e) (list-ref e 0))
(define (edit-to e) (list-ref e 1))
(define (edit-reversed? e) (list-ref e 2))
(define (edit-text e) (list-ref e 3))

;; Rewrite each region, highest offset first so the offsets ahead of it stay
;; valid. Successive edits inside one command land in a single undo revision.
(define (apply-edits! edits)
  (for-each
    (lambda (e)
      (set-current-selection-object!
        (range->selection (range (edit-from e) (edit-to e))))
      (replace-selection-with (edit-text e)))
    (sort edits (lambda (a b) (> (edit-from a) (edit-from b))))))

;; Put the selections back over the rewritten regions and move the primary onto
;; `primary`. `edits` are in ascending offset order; each region shifts by the
;; cumulative length change of the regions before it.
(define (reselect! edits primary)
  (let loop ([es edits]
             [delta 0]
             [ranges '()])
    (cond
      [(null? es)
        (set-selection-ranges! (reverse ranges))
        (set-current-selection-primary-index! primary)]
      [else
        (let* ([e (car es)]
               [from (+ (edit-from e) delta)]
               [len (string-length (edit-text e))]
               [to (+ from len)]
               [delta (+ delta (- len (- (edit-to e) (edit-from e))))])
          (loop (cdr es)
            delta
            (cons (if (edit-reversed? e) (range to from) (range from to))
              ranges)))])))

;; push-range-to-selection! makes the range it pushed the primary one, so the
;; primary index has to be set after the last push, never before.
(define (set-selection-ranges! ranges)
  (when (pair? ranges)
    (set-current-selection-object! (range->selection (car ranges)))
    (for-each push-range-to-selection! (cdr ranges))))

;; Reorder the text under the selections by `strategy`, in groups of the pending
;; count. Every fragment is read from the pre-edit rope before anything is
;; written, so the fragments cannot be read through each other's edits.
;;
;; The ranges come back in document order and the primary index indexes that
;; order, so neither is re-sorted here.
(define (reorder strategy)
  (let* ([selection (current-selection-object)]
         [ranges (selection->ranges selection)]
         [n (length ranges)])
    (when (> n 1)
      (let* ([rope (current-rope)]
             [fragments (map (lambda (r)
                              (range-text rope (range->from r) (range->to r)))
                         ranges)]
             [perm (reorder-permutation n
                    (effective-group (editor-count) n)
                    strategy)]
             [edits (map (lambda (r source)
                          (list (range->from r)
                            (range->to r)
                            (range-reversed? r)
                            (list-ref fragments source)))
                     ranges
                     perm)])
        (apply-edits! edits)
        (reselect! edits
          (primary-destination perm (selection->primary-index selection)))))))

;;@doc
;; Rotate the contents of each group of count selections forward
(define (rotate-selection-contents-forward) (reorder 'forward))

;;@doc
;; Rotate the contents of each group of count selections backward
(define (rotate-selection-contents-backward) (reorder 'backward))

;;@doc
;; Reverse the contents of each group of count selections
(define (reverse-selection-contents) (reorder 'reverse))
