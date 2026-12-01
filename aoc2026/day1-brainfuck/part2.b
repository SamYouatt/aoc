staging area
@0 i
@1 i_copy
@2 cand
@3 best_count
@4 best_id
@5 answer
@6 a
@7 b
@8 temp
@9 flag
@10 result
@11 slots_left

parsing area
@12 total_rounds
@13 in
@14 scratch

rest of the tape is then for the freq map
@15 carry0 marker0 count0
@18 carry1 marker1 count1

Part 2 is the same as part 1 but finds the three least common IDs

Step 1 build the frequency map same as part 1
>>>>>>>>>>>>>,[----------[>++++++[<------>-]<--<[->>++++++++++<<]>>[-<<+>>]<<>[-<+>]<>,----------]<[->>>+<<<]>>>[[->>>+<<<]>>>-<<<>>>>+<]>>+<[<<<]<<<<>,]

Step 2 find the smallest counts
set answer to 1 and rounds to 3 and open the rounds loop same as part 1
<<<<<<<<+>>>>>>>+++
[
reset i and best_id to 0 and best_count to the biggest possible value
<<<<<<<<<<<<[-]>>>[-]->[-]  after clearing best_count subtract 1 so it wraps round to the max int value so anything else will be better

set slots_left to 1000
>>>>>>><<++++++++++[>++++++++++[>++++++++++<-]<-]>>
[
  fetch the count for slot i into cand
  <<<<<<<<<<<[->+>>>>>>>>>>>>>>+<<<<<<<<<<<<<<<]>[-<+>]<>>>>>>>>>>>>>>>[[->>>+<<<]>>>-<<<>>>>+<]>>[-<<+>>>+<]>[-<+>]<<<>[<[-<<<+>>>]<<]<[-<<<<<<<<<<<<<+>>>>>>>>>>>>>]

  @cand
  <<<<<<<<<<<<<
  [  skip this slot if cand is 0 because that id never appeared

  copy cand into b
  [->>>>>+>+<<<<<<]>>>>>>[-<<<<<<+>>>>>>]<<<<<<
  > @best_count
  copy best_count into a
  [->>>+>>+<<<<<]>>>>>[-<<<<<+>>>>>]<<<<<

  compare same as part 1 but because a and b swapped result is 1 when cand is smaller
  >>>>>>+<<<[->[->>-<<[->+<]]>[-<+>]>[>+<<<<[-]>>>-]+<<<]>>>[-]<<[-]

  keep the best
  >>>[<<<<<<<[-]<[->+<]>>[-]<<<<[->>>>+<<<+<]>[-<+>]<>>>>>>>>>>-]<<<<<<<<[-]
  ]

  i plus 1 and slots_left minus 1 and close the slots loop same as part 1
  <<+>>>>>>>>>>>-
]

multiplying
<<<<<<<[->>>>>>>>>>>+<<<<<<<+<<<<]>>>>[-<<<<+>>>>]<<<<>>>>>>>>>>>[[->>>+<<<]>>>-<<<>>>>+<]>>[-]<[<<<]<<<<<<<<<<<[->+<]>[-<<[->+>>+<<<]>>>[-<<<+>>>]<]<<<[-]>[-]<<<<[-]>>>>>>>>>>>>-
]#

print the answer
<<<<<<<[->>>>>>>>>>+<<<<<<<<<<]>>>>>>>>>>>>>>[<<<<[->>>+<<<]>>>>>>>]<<<<[->>>>>+<<<<<]>>>>>[>++++++++++<[->-[>+>>]>[+[-<+>]>+>>]<<<<<]>[-]++++++[>++++++++<-]>>]<[.<<<]++++++++++.