;; Copyright (C) 2026 Tom Waddington
;;
;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU Affero General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;;; reorder.scm - the permutation arithmetic
;;;
;;; Selections are reordered in consecutive groups. Each group is rotated or
;;; reversed within itself; a trailing partial group is reordered within
;;; whatever is left of it. Five selections in groups of three give [0 1 2] and
;;; [3 4].

(provide effective-group reorder-permutation primary-destination)

;; The count is the group size. A count of 1 means the whole selection is one
;; group: Helix hands Steel a count of 1 for "no count given" as well as for an
;; explicit 1, and rotating within groups of one does nothing, so the useful
;; reading wins.
(define (effective-group count n)
  (if (<= count 1) n (min count n)))

;; (indices 3) => '(0 1 2)
(define (indices n)
  (let loop ([i (- n 1)] [acc '()])
    (if (< i 0) acc (loop (- i 1) (cons i acc)))))

;; Source indices for one group of `len` selections beginning at `start`, in
;; destination order. Forward rotation moves each fragment one place later, so
;; the fragment arriving at offset j came from j - 1.
(define (group-sources start len strategy)
  (map (lambda (j)
        (+ start
          (cond
            [(equal? strategy 'forward) (modulo (- j 1) len)]
            [(equal? strategy 'backward) (modulo (+ j 1) len)]
            [else (- len 1 j)])))
    (indices len)))

;; A list of `n` source indices: element d is the index of the fragment that
;; ends up at position d. `strategy` is 'forward, 'backward or 'reverse.
(define (reorder-permutation n group strategy)
  (let loop ([start 0] [out '()])
    (if (>= start n)
      (reverse out)
      (let ([len (min group (- n start))])
        (loop (+ start group)
          (append (reverse (group-sources start len strategy)) out))))))

;; Where the fragment at `primary` ended up, so the primary selection can follow
;; its own content. Inverting the permutation rather than repeating the modular
;; arithmetic keeps the two from drifting apart.
(define (primary-destination perm primary)
  (let loop ([ps perm] [d 0])
    (cond
      [(null? ps) primary]
      [(equal? (car ps) primary) d]
      [else (loop (cdr ps) (+ d 1))])))
