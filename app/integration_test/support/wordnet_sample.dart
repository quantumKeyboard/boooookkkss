// Generated from packages/dictionary/test/data/dict (the builder's tiny WordNet-format sample) so the integration
// tests can build a real database on a device where the repo is not present. Do not edit.
const wordnetSampleFiles = <String, String>{
  'adj.exc': r'''better good
best good
worse bad
worst bad
happier happy
''',
  'adv.exc': r'''best well
better well
worse badly
''',
  'data.adj': r'''  1 This software and database is being provided to you, the LICENSEE, by  
  2 Princeton University under the following license (sample, trimmed for tests).  
00000100 00 a 01 good 0 001 ! 00000200 a 0101 | having desirable or positive qualities especially those suitable for a thing specified; "good news from the hospital"; "a good report card"  
00000200 00 a 01 bad 0 001 ! 00000100 a 0101 | having undesirable or negative qualities; "a bad idea"; "a bad little boy"  
00000300 00 a 01 happy 0 002 ! 00000400 a 0101 & 00000500 s 0000 | enjoying or showing or marked by joy or pleasure; "a happy smile"; "spent many happy years in that city"  
00000400 00 a 01 unhappy 0 001 ! 00000300 a 0101 | experiencing or marked by or causing sadness or sorrow or discontent; "unhappy over a love affair"  
00000500 00 s 01 glad 0 001 & 00000300 a 0000 | showing or causing joy and pleasure; especially made happy; "glad you are here"  
''',
  'data.adv': r'''  1 This software and database is being provided to you, the LICENSEE, by  
  2 Princeton University under the following license (sample, trimmed for tests).  
00000100 00 r 01 well 0 001 ! 00000200 r 0101 | in a good or proper or satisfactory manner or to a suitable extent; "the child behaves well"  
00000200 00 r 01 badly 0 001 ! 00000100 r 0101 | in a poor or unfavorable or inauspicious manner; "he performed badly on the exam"  
''',
  'data.noun': r'''  1 This software and database is being provided to you, the LICENSEE, by  
  2 Princeton University under the following license (sample, trimmed for tests).  
00000100 00 n 01 run 0 000 | the act of running; traveling on foot at a fast pace; "he broke into a run"; "his daily run keeps him fit"  
00000200 00 n 02 run 1 tally 0 000 | a score in baseball made by a runner touching all four bases safely; "the Yankees scored 3 runs in the bottom of the 9th"  
00000300 00 n 01 running 0 000 | the act of running as a form of exercise  
00000400 00 n 01 mouse 0 000 | any of numerous small rodents typically resembling diminutive rats having pointed snouts and small ears on elongated bodies with slender usually hairless tails  
00000500 00 n 02 mouse 1 computer_mouse 0 000 | a hand-operated electronic device that controls the coordinates of a cursor on your computer screen as you move it around on a pad; on the bottom of the device is a ball that rolls on the surface of the pad; "a mouse takes much more room than a trackball"  
00000600 00 n 01 party 0 000 | an organization to gain political power; "in 1992 Perot threatened to start a third party"  
00000700 00 n 03 party 1 social_gathering 0 social_affair 0 000 | a group of people gathered together for pleasure; "she gave a party for her sister"  
00000800 00 n 01 box 0 000 | a (usually rectangular) container; may have a lid; "he rummaged through a box of spare parts"  
00000900 00 n 01 study 0 000 | applying the mind to learning and understanding a subject (especially by reading); "mastering a second language requires a lot of work"  
00001000 00 n 02 ice_cream 0 icecream 0 000 | a dessert made by freezing a mixture of cream and sugar and flavorings  
00001100 00 n 01 good 0 000 | benefit; "for your own good"; "what's the good of worrying?"  
00001200 00 n 02 Sunday 0 Lord's_Day 0 000 | the first day of the week; observed as a day of rest and worship by most Christians  
00001300 00 n 01 goose 0 000 | any of numerous large wild or domesticated web-footed birds  
''',
  'data.verb': r'''  1 This software and database is being provided to you, the LICENSEE, by  
  2 Princeton University under the following license (sample, trimmed for tests).  
00000100 00 v 01 run 0 000 01 + 02 00 | move fast by using one's feet, with one foot off the ground at any given time; "Don't run--you'll be out of breath"; "The children ran to the store"  
00000200 00 v 02 run 1 operate 0 000 | direct or control; projects, businesses, etc.; "She is running a relief operation in the Sudan"  
00000300 00 v 02 study 0 take 5 000 | be a student of a certain subject; "She is reading for the bar exam"  
00000400 00 v 01 box 0 000 | hit with the fist; "I'll box your ears!"  
00000500 00 v 01 be 0 000 | have the quality of being; (copula, used with an adjective or a predicate noun); "John is rich"; "This is not a good answer"  
''',
  'index.adj': r'''  1 This software and database is being provided to you, the LICENSEE, by  
  2 Princeton University under the following license (sample, trimmed for tests).  
bad a 1 0 1 0 00000200  
glad a 1 0 1 0 00000500  
good a 1 0 1 0 00000100  
happy a 1 0 1 0 00000300  
unhappy a 1 0 1 0 00000400  
''',
  'index.adv': r'''  1 This software and database is being provided to you, the LICENSEE, by  
  2 Princeton University under the following license (sample, trimmed for tests).  
badly r 1 0 1 0 00000200  
well r 1 0 1 0 00000100  
''',
  'index.noun': r'''  1 This software and database is being provided to you, the LICENSEE, by  
  2 Princeton University under the following license (sample, trimmed for tests).  
box n 1 0 1 0 00000800  
computer_mouse n 1 0 1 0 00000500  
good n 1 0 1 0 00001100  
goose n 1 0 1 0 00001300  
ice_cream n 1 0 1 0 00001000  
icecream n 1 0 1 0 00001000  
lord's_day n 1 0 1 0 00001200  
mouse n 2 0 2 0 00000400 00000500  
party n 2 0 2 0 00000700 00000600  
run n 2 0 2 0 00000100 00000200  
running n 1 0 1 0 00000300  
social_affair n 1 0 1 0 00000700  
social_gathering n 1 0 1 0 00000700  
study n 1 0 1 0 00000900  
sunday n 1 0 1 0 00001200  
tally n 1 0 1 0 00000200  
''',
  'index.verb': r'''  1 This software and database is being provided to you, the LICENSEE, by  
  2 Princeton University under the following license (sample, trimmed for tests).  
be v 1 0 1 0 00000500  
box v 1 0 1 0 00000400  
operate v 1 0 1 0 00000200  
run v 2 0 2 0 00000100 00000200  
study v 1 0 1 0 00000300  
take v 1 0 1 0 00000300  
''',
  'noun.exc': r'''geese goose
mice mouse
men man
''',
  'verb.exc': r'''am be
are be
been be
is be
was be
were be
ran run
running run
studied study
''',
};
