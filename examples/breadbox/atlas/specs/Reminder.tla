------------------------------ MODULE Reminder ------------------------------
(* The reminder job of Breadbox (RFC 0001). It handles each order in two     *)
(* steps: write a row into the table, and send the e-mail. It can stop       *)
(* between the two, and then it runs again. Is there an order of the steps   *)
(* in which nobody gets two e-mails (PRD 0001, M2)?                          *)
(*                                                                           *)
(* TLC, the checker, tries every way in which the steps below can follow     *)
(* each other. Run it with: scripts/spec-check.sh examples/breadbox          *)
EXTENDS Naturals

CONSTANTS
    Orders,      \* the orders of this morning; two are enough
    MaxCrashes,  \* how often the job may stop; two are enough
    SendFirst    \* TRUE: send, then write the row. FALSE: the other way round

VARIABLES
    table,       \* the orders that have a row; it survives a crash
    mails,       \* how many e-mails each order got; nobody can take them back
    hand,        \* the order between its two steps, or "nothing"
    crashes      \* how often the job stopped so far

vars == <<table, mails, hand, crashes>>

\* What it looks like at 5:30.
Init ==
    /\ table = {}
    /\ mails = [o \in Orders |-> 0]
    /\ hand = "nothing"
    /\ crashes = 0

\* x' is the value of x after the step.
WriteRow(o) == table' = table \cup {o} /\ UNCHANGED mails
Send(o)     == mails' = [mails EXCEPT ![o] = @ + 1] /\ UNCHANGED table

\* The first step, for an order that has no row yet.
Begin(o) ==
    /\ hand = "nothing"
    /\ o \notin table
    /\ IF SendFirst THEN Send(o) ELSE WriteRow(o)
    /\ hand' = o
    /\ UNCHANGED crashes

\* The second step, for the order in hand.
Finish ==
    /\ hand /= "nothing"
    /\ IF SendFirst THEN WriteRow(hand) ELSE Send(hand)
    /\ hand' = "nothing"
    /\ UNCHANGED crashes

\* The job stops and is started again. It forgets what it had in hand.
Crash ==
    /\ crashes < MaxCrashes
    /\ crashes' = crashes + 1
    /\ hand' = "nothing"
    /\ UNCHANGED <<table, mails>>

\* Every order has its row. Nothing is left to do.
AllDone == hand = "nothing" /\ table = Orders

Next == (\E o \in Orders : Begin(o)) \/ Finish \/ Crash \/ (AllDone /\ UNCHANGED vars)

Spec == Init /\ [][Next]_vars

-----------------------------------------------------------------------------
\* What must be true after every step.

NeverTwice == \A o \in Orders : mails[o] <= 1

\* Not true when the row comes first, and RFC 0001 says so.
NobodyForgotten == AllDone => \A o \in Orders : mails[o] >= 1
=============================================================================
