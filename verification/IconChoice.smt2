; Compare a candidate a with incumbent b, preferring the last equal
; score. Area and Manhattan distance are bounded independently, covering
; every legal icon geometry, even when one dimension is encoded as zero.
(set-logic QF_LIA)
(declare-const defaultSize Bool)
(declare-const depthA Int)
(declare-const depthB Int)
(declare-const areaA Int)
(declare-const areaB Int)
(declare-const distA Int)
(declare-const distB Int)
(declare-const fitsA Bool)
(declare-const fitsB Bool)
(define-fun valid ((depth Int) (area Int) (dist Int)) Bool
  (and (<= 0 depth 65535) (<= 1 area 65536) (<= 0 dist 8190)))
(assert (valid depthA areaA distA))
(assert (valid depthB areaB distB))
(define-fun score ((depth Int) (area Int) (dist Int) (fits Bool)) Int
  (ite defaultSize (+ (* depth 65537) area)
       (+ (- (ite fits 1000000000 0) (* dist 65536)) depth)))
(define-fun preferred () Bool
  (ite defaultSize
       (ite (= depthA depthB) (>= areaA areaB) (> depthA depthB))
       (ite (= fitsA fitsB)
            (ite (= distA distB) (>= depthA depthB) (< distA distB))
            fitsA)))
(assert (xor preferred (>= (score depthA areaA distA fitsA)
                           (score depthB areaB distB fitsB))))
(check-sat)
