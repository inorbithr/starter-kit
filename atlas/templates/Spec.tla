-------------------------------- MODULE Spec --------------------------------
(* What this is a model of, and the record that it belongs to.               *)
(* The question it answers, in one sentence.                                 *)
(*                                                                           *)
(* Copy it to atlas/specs/<Name>.tla, copy Spec.cfg beside it, and write     *)
(* <Name> behind MODULE too. As it stands it runs: two workers, one job.     *)
EXTENDS Naturals

CONSTANTS Workers      \* two are enough for almost every bug

VARIABLES
    holder,            \* the worker that has the job, or "nobody"
    done               \* how often the job was done

vars == <<holder, done>>

Init == holder = "nobody" /\ done = 0

\* One step for one function of your code. First when it can happen, then what
\* changes. x' is the value of x after the step.
Take(w) == holder = "nobody" /\ done = 0 /\ holder' = w /\ UNCHANGED done
Work(w) == holder = w /\ done' = done + 1 /\ holder' = "nobody"

\* A crash, a lost message, a second click: whatever can happen, as a step too.
Crash(w) == holder = w /\ holder' = "nobody" /\ UNCHANGED done

Next == (\E w \in Workers : Take(w) \/ Work(w) \/ Crash(w))
        \/ (done = 1 /\ UNCHANGED vars)

Spec == Init /\ [][Next]_vars

-----------------------------------------------------------------------------
\* What must be true after every step. Name it in the record.
OnlyOnce == done <= 1
=============================================================================
