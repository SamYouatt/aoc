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


Step 1 is to read each value in parse it to number and then build out a frequency map

>>>>>>>>>>>>>,
[

parsing
----------
[
  >++++++[<------>-]<--
  <[->>++++++++++<<]>>[-<<+>>]<<
  >[-<+>]<
  >,----------
]<

[->>>+<<<] move in to carry_in
>>>

[
shift value to its destination
[->>>+<<<]>>>-<<< move to next carry and decrement
>>>>+ set marker @marker
< @carry
]
>>+ set count
<[<<<]< return to home
<<< return to parser

>,
] @in
#


Step 2 is finding biggest values
plan is to sweep all slots to find the biggest then set its count to 0 then repeat to get the other two

set answer to 1
<<<<<<<<+

reuse total from parsing area as our counter for how many numbers we've found
>>>>>>>+++
[
reset i best_id and best_count to 0
<<<<<<<<<<<<[-]>>>[-]>[-] @4
  
set slots_left to 1000 which counts down how many slots are left to check
>>>>>>><<++++++++++[>++++++++++[>++++++++++<-]<-]>> @11

  [
  go from slots_left to i
  <<<<<<<<<<<
  copy i into carry0 using i_copy as temp
  [->+>>>>>>>>>>>>>>+<<<<<<<<<<<<<<<]>[-<+>]<
  go from i to carry0
  >>>>>>>>>>>>>>>
  find slot i this is the same as we did for the freq map above but condensed
  [[->>>+<<<]>>>-<<<>>>>+<] @ carryi
  copy counti into carryi
  >>[-<<+>>>+<]>[-<+>]<<<
  hop the copy left from carry to carry until the marker is 0 (slot 0)
  >[<[-<<<+>>>]<<]<
  move carry0 into cand
  [-<<<<<<<<<<<<<+>>>>>>>>>>>>>] still on carry0

  compare to current max
  <<<<<<<<<<<<< @cand
  copy cand into a
  [->>>>+>>+<<<<<<]>>>>>>[-<<<<<<+>>>>>>]<<<<<<
  > @best_count
  copy best_count into b
  [->>>>+>+<<<<<]>>>>>[-<<<<<+>>>>>]<<<<<
  >>>>>>+  flag = 1
  <<<
  [  while a is not 0
    -  a minus 1
    >[  if b is not 0
      -  b minus 1
      >>-  clear flag
      <<  back on b
      [->+<]  move the rest of b into temp so the if exits
    ]
    >  @temp
    [-<+>]  move temp back into b
    >[  else if flag still 1 then b ran out first so cand is bigger
      >+  result = 1
      <<<<[-]  clear a so the loop ends
      >>>-  clear flag
    ]
    +  flag = 1 again for the next pass
    <<<]  end while a
    >>>[-]<<[-]  clear flag and b

  keep whichever bigger
  >>>[  if result is not 0
    <<<<<<<[-]  clear best_count
    <  @cand
    [->+<]  move cand into best_count
    >>[-]  clear best_id
    <<<<  @i
    copy i into best_id
    [->>>>+<<<+<]>[-<+>]<
    >>>>>>>>>>-  clear result
  ]
  <<<<<<<<[-]  clear cand

  <<+  i plus 1
  >>>>>>>>>>>-  slots_left minus 1 and end back on slots_left
]

remove the winner
<<<<<<<  on best_id
  copy best_id into carry0 using temp
[->>>>>>>>>>>+<<<<<<<+<<<<]>>>>[-<<<<+>>>>]<<<<
>>>>>>>>>>>  on carry0
[[->>>+<<<]>>>-<<<>>>>+<]  walk out to slot best_id
>>[-]  clear its count
<[<<<]<  walk home on the marker track to carry0

multiply
<<<<<<<<<<  @answer
[->+<]  move answer into a
>[  while a is not 0
  -  a minus 1
  <<  on best_id
  add best_id to answer using b as temp
  [->+>>+<<<]>>>[-<<<+>>>]
<]  end while a
<<<[-]>[-]<<<<[-]  clear best_count and best_id and i

>>>>>>>>>>>>-  rounds minus 1 and end back on total_rounds
]

#
print the answer 
<<<<<<<  @answer
[->>>>>>>>>>+<<<<<<<<<<]  move answer into carry0
>>>>>>>>>>  on carry0
>>>>[<<<<[->>>+<<<]>>>>>>>]  carry it right slot by slot until the next marker is 0
<<<<  on the carry of the last marked slot holding answer
[->>>>>+<<<<<]>>>>>  move it 5 right into empty tape with a 0 just left of it
[>++++++++++<[->-[>+>>]>[+[-<+>]>+>>]<<<<<]>[-]++++++[>++++++++<-]>>]  divmod by 10 storing each digit as a character
<[.<<<]  walk back left printing the digits
++++++++++.  newline