# whatIsAt.tcl -- turn a violation box into cell names.
#
#   innovus> source whatIsAt.tcl
#   innovus> whatIsAt 6.032 7.600 8.320
#
# verifyGeometry reports a placement-context violation as geometry, and names
# only one of the two cells involved:
#
#   SPContextConstraintViolation violation, Inst DCAP_incr_T_0_3 and its
#   neighbor violate cell context constraint,
#   (x=0.0000, y=0.7200)[6.0320,7.6000][6.0320,8.3200]
#
# The two bracketed pairs are the offending edge. Here they share x, so it is
# a zero-width vertical segment at x=6.032 running from y=7.600 to y=8.320 --
# 0.72 um, exactly one GF22_SST row. That is the abutment edge between two
# cells in one row. The leading (x=0.0000, y=0.7200) is the spacing the rule
# demands, not a location.
#
# "its neighbor" is the cell on the other side of that edge, and the whole
# point of the rule is which pair of cells may touch, so you need both names.
#
proc whatIsAt {x ylo {yhi ""} {tol 0.002}} {
  if {$yhi eq ""} { set yhi $ylo }

  set rows {}
  foreach inst [dbGet -e top.insts] {
    # join flattens the one level of nesting dbGet may add, so this works
    # whether .box comes back as {a b c d} or {{a b c d}}.
    if {[catch {set b [join [dbGet $inst.box]]}]} { continue }
    if {[llength $b] < 4} { continue }
    foreach {llx lly urx ury} $b break

    # A cell in the row above starts exactly where this row ends, so merely
    # touching the y boundary must not count -- require real overlap. Unless
    # the reported edge is itself degenerate in y (a horizontal edge), in
    # which case touching is all there is.
    if {[expr {$yhi - $ylo}] <= [expr {2 * $tol}]} {
      set yloIn [expr {$ylo - $tol}]
      set yhiIn [expr {$yhi + $tol}]
    } else {
      set yloIn [expr {$ylo + $tol}]
      set yhiIn [expr {$yhi - $tol}]
    }
    if {$ury <= $yloIn}            { continue }
    if {$lly >= $yhiIn}            { continue }
    if {$urx < [expr {$x - $tol}]} { continue }
    if {$llx > [expr {$x + $tol}]} { continue }

    set side "spans"
    if {abs($urx - $x) <= $tol} { set side "left of" }
    if {abs($llx - $x) <= $tol} { set side "right of" }

    lappend rows [list $llx [dbGet $inst.name] [dbGet $inst.cell.name] \
                       $side [format "%.4f %.4f %.4f %.4f" $llx $lly $urx $ury]]
  }

  if {[llength $rows] == 0} {
    puts "nothing found touching x=$x over y=$ylo..$yhi (tol $tol)"
    puts "widen it: whatIsAt $x $ylo $yhi 0.05"
    return
  }

  puts [format "%-24s %-24s %-9s %s" "instance" "cell" "side" "box"]
  foreach r [lsort -real -index 0 $rows] {
    puts [format "%-24s %-24s %-9s %s" \
          [lindex $r 1] [lindex $r 2] [lindex $r 3] [lindex $r 4]]
  }
}
