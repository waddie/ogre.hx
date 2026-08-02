;; Copyright (C) 2026 Tom Waddington
;;
;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU Affero General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;;; test-reorder.scm - group-wise permutation arithmetic
;;;
;;; Run from the repo root: steel tests/test-reorder.scm
;;;
;;; The expected permutations come from the pre-#13985 Rust, which chunked the
;;; fragments and called rotate_right(1) / rotate_left(1) / reverse() on each
;;; chunk.

(require "steel-test/test.scm")
(require "../src/reorder.scm")

;;;; ---------------------------------------------------------------------------
;;;; Group sizing
;;;; ---------------------------------------------------------------------------

(deftest a-count-of-one-is-the-whole-selection
  ;; Helix cannot tell "no count" from an explicit 1, and groups of one would
  ;; be a no-op, so 1 means everything.
  (is (= 5 (effective-group 1 5)))
  (is (= 5 (effective-group 0 5))))

(deftest a-count-is-clamped-to-the-selection-count
  (is (= 5 (effective-group 9 5)))
  (is (= 3 (effective-group 3 5))))

;;;; ---------------------------------------------------------------------------
;;;; Permutations
;;;; ---------------------------------------------------------------------------

(deftest one-group-rotates-everything-by-one
  (is (equal? '(4 0 1 2 3) (reorder-permutation 5 5 'forward)))
  (is (equal? '(1 2 3 4 0) (reorder-permutation 5 5 'backward)))
  (is (equal? '(4 3 2 1 0) (reorder-permutation 5 5 'reverse))))

(deftest pairs-rotate-within-themselves
  ;; Groups [0 1] [2 3] [4]. Forward and backward are the same on a pair, and
  ;; so is reverse.
  (is (equal? '(1 0 3 2 4) (reorder-permutation 5 2 'forward)))
  (is (equal? '(1 0 3 2 4) (reorder-permutation 5 2 'backward)))
  (is (equal? '(1 0 3 2 4) (reorder-permutation 5 2 'reverse))))

(deftest a-trailing-partial-group-is-reordered-on-its-own
  ;; Groups [0 1 2] [3 4]: the last two swap rather than sitting still.
  (is (equal? '(2 0 1 4 3) (reorder-permutation 5 3 'forward)))
  (is (equal? '(1 2 0 4 3) (reorder-permutation 5 3 'backward)))
  (is (equal? '(2 1 0 4 3) (reorder-permutation 5 3 'reverse))))

(deftest a-trailing-group-of-one-stands-still
  (is (equal? '(2 0 1 3) (reorder-permutation 4 3 'forward))))

(deftest even-groups-divide-cleanly
  (is (equal? '(2 0 1 5 3 4) (reorder-permutation 6 3 'forward)))
  (is (equal? '(1 2 0 4 5 3) (reorder-permutation 6 3 'backward)))
  (is (equal? '(2 1 0 5 4 3) (reorder-permutation 6 3 'reverse))))

(deftest a-group-wider-than-the-selection-is-one-group
  (is (equal? '(2 0 1) (reorder-permutation 3 3 'forward)))
  (is (equal? (reorder-permutation 3 3 'forward)
       (reorder-permutation 3 (effective-group 9 3) 'forward))))

(deftest a-single-selection-goes-nowhere
  (is (equal? '(0) (reorder-permutation 1 1 'forward)))
  (is (equal? '() (reorder-permutation 0 0 'forward))))

;;;; ---------------------------------------------------------------------------
;;;; The primary selection follows its content
;;;; ---------------------------------------------------------------------------

(deftest the-primary-moves-with-its-fragment
  (let ([perm (reorder-permutation 5 5 'forward)])
    (is (= 1 (primary-destination perm 0)))
    (is (= 0 (primary-destination perm 4)))))

(deftest the-primary-moves-within-its-own-group
  (let ([perm (reorder-permutation 5 2 'forward)])
    (is (= 1 (primary-destination perm 0)))
    (is (= 2 (primary-destination perm 3)))
    ;; alone in the trailing group, so it stays put
    (is (= 4 (primary-destination perm 4)))))

(deftest reversing-mirrors-the-primary
  (let ([perm (reorder-permutation 5 5 'reverse)])
    (is (= 3 (primary-destination perm 1)))
    (is (= 2 (primary-destination perm 2)))))

(deftest backward-is-the-inverse-of-forward
  (let ([fwd (reorder-permutation 6 3 'forward)]
        [bwd (reorder-permutation 6 3 'backward)])
    (for-each (lambda (i)
               (is (= i (primary-destination bwd (primary-destination fwd i)))))
      '(0 1 2 3 4 5))))

(run-tests!)
