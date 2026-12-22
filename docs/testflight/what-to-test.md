# From My Father: what to test (first build)

1. First run: enter your name, tap Start.
2. Write a Morning note, For them. Save.
3. Write an Evening note, Private. Save. Open All notes: it shows as Private note until you unlock.
4. Open For your family. It should say "Copied to iCloud Drive" within a few seconds.
5. In the Files app, open iCloud Drive, then From My Father. Check that "Read this first.txt" and "Notes 2026.txt" are there,
   that the morning note is in it, and that the private note is not.
6. Tomorrow: open the app. A past note should come back at the top.

Report: anything that looked wrong, any step that took more than one try, and whether the From My Father folder appeared in Files.

## Device checks the code relies on (Graham, first test build)

7. The home screen label: is "From My Father" cut off? If it is, say so (the name under the icon can be shorter than the store name).
8. Turn iCloud Drive off for From My Father, write a note: For your family should say the copy is only on this phone, and Home shows a line. Turn it back on: the next copy goes to iCloud Drive and the On My iPhone copy disappears.
9. Delete the app and install it again from TestFlight. Start, write a note. The For your family page should say "Checking" or offer Keep both, and the earlier "Notes 2026.txt" in iCloud Drive must be unchanged. Tap Keep both: a "Notebook from [month year]" folder appears inside From My Father with the new note.
10. Repeat check 9 with the phone in airplane mode until after Start: the family page should stay at Checking, never Copied, until the phone is back online.
11. Reinstall a second time in the same month and tap Keep both: expect it may take two taps, ending in a "Notebook from [month year] 2" folder.
12. In Files, confirm the hidden marker reached iCloud: after the first copy, Copy now on the next visit says Copied, not Checking.

## Build 2 (writing revision)

13. A long note that came back pushes "Write to yourself." down but it stays easy to reach.
14. Typing a long note: when the title offer appears, the text doesn't jump away from the cursor.
15. In a note several pages long, the cursor stays visible while typing.
16. Opening a new note puts the cursor in the page straight away.
17. At the largest text size (Settings, Accessibility, Display and Text Size), the Answer, Keep, Edit and Delete words wrap into a column instead of clipping.
18. Make a note with an answer Private, then open the family folder: neither appears.
19. Under Notes, open a note with an answer: edit the answer, then delete it. The note stays.
20. Open one of your build 1 morning or evening notes and edit it: its labelled parts stay.

## Build 4 (design review fixes)

21. Today shows one past note. Leave the app and come back several times: it stays the same until tomorrow.
22. Start a note, leave the app, swipe it away in the app switcher, open the app and tap "Write to yourself.": the text is back.
23. Start a Private note, leave the app for a moment and come back: the text is covered; Unlock shows it again, unchanged.
24. With private notes unlocked, open the app switcher: the app's picture shows a blank page, not your notes.
25. Tap Cancel on a note with text: it asks before discarding.
26. Answer and Keep look different: Answer is blue, Keep is ink; Kept is underlined. Check in light and dark.
27. Family: "Read it as they will" opens Read this first and this year's notes. Read the readme once.
28. At the largest text size, the words at the bottom stay readable (hold one to see it large), and while writing the footer never covers the text.
29. A long note on Today shows its opening and Read on.

## Build 5 (app lock)

30. Family, Opening the app: tap Lock with Face ID. Face ID is asked for once, then it says the lock is on.
31. Leave the app and come back: everything is covered and Face ID is asked for. After it, private notes are unlocked too.
32. Cancel Face ID at the lock: Unlock stays on screen and nothing behind it shows or can be tapped.
33. Start writing a note, leave the app, come back: the sheet is covered; after Face ID the text is still there.
34. Turn off the lock on Family: the app opens without Face ID next time.
35. Lock on: open "Read it as they will", go to the home screen, look at the app switcher (no notes visible), come back and cancel Face ID: nothing readable behind the lock.

## Build 8 (fixes after the review of PRs 6 and 7)

36. Start a note, close the app from the app switcher, open it: Today says "Continue your unfinished note" with when it was last written and how many words. For an Only me note it says "Only me" and never shows the text.
37. Scan a page, and on the crop screen go to the home screen: the app switcher shows a blank page. With the lock on, come back: the crop screen is gone and nothing of the photo shows.
38. On the crop screen, Whole page selects the full photo; with VoiceOver, swipe up and down on a corner to move it.
39. Turn the camera off for From My Father in Settings, then tap Scan page, Take a photo: the app explains and offers Open Settings.
40. Write a note longer than three pages, then Family, Print or Save Book PDF, Save PDF: the share sheet opens and the whole note is in the PDF; compare the last words on each page with the next page's first words. Try Print too.
41. Open a note, Delete: it asks first. After deleting, Undo shows for ten seconds above the tab bar, and VoiceOver announces it.
42. Discard a new note with a changed date, then Undo discard: the text and the chosen date come back.
43. Open an old note, open its date, tap Done without changing the day, Save: its time is unchanged. Move it to another day: it shows 12:00 PM.
44. Add the Lock Screen widget and lock the phone: it says "A note came back." and nothing else. On the Home Screen, the text shows only when the phone is unlocked.
45. Settings is a word at the top of Today, Notes and Family. In Settings, Read it as they will opens the files.
46. Notes filters read All, Returning, Answered, Only me. A search with no results says "No notes match."
47. Save Backup ZIP, close the share sheet, then turn the lock on and leave the app with a share sheet open: it closes.
48. Write back to a note from Notes, Discard, then Undo discard: the answer sheet comes back with the text.
49. Lock on: Save Backup ZIP to Files completes. Note: with the lock on, leaving the app closes any share or print sheet.
