import Foundation

/// Every user-facing string, in one place. The copy deck in docs/plan.md matches this file.
/// Rules: plain words, no exclamation marks, no guilt, no pronouns for other people.
enum Copy {
    static let appName = "From My Father"

    enum Welcome {
        static let title = "From My Father"
        static let lead = "A notebook you write to yourself."
        static let body = "What you write comes back to you, one note a day. Notes marked For my children are copied as plain text to your iCloud Drive, so your family can read them one day, without this app. Notes marked Only me stay locked on your devices. Nobody else can read them, including your family."
        static let whoSees = "Who sees what, and when"
        static let whoSeesBody = "You see every note. Your family sees only notes marked For my children, and only as files in iCloud Drive, after they can open that folder. Notes marked Only me never leave this app in readable form."
        static let nameLabel = "Your name, as your family should see it"
        static let namePlaceholder = "Name"
        static let start = "Start"
    }

    enum Home {
        static let emptyReturn = "What you write today starts coming back tomorrow."
        static func returnedHeading(_ relative: String) -> String { "From you, \(relative)" }
        static let privateLocked = "A private note came back. Unlock to read it."
        static let privateWaiting = "Your private notes are locked. Unlock them and one can come back."
        static let dismiss = "OK"
        static let writePlaceholder = "Write to yourself."
        static let writeHint = "A line, or a few pages. It finds its own shape."
        static let writeNew = "Write a new note"
        static let writeBack = "Write back"
        static let returnMore = "Return more"
        static let returning = "Returning"
        static let stopReturning = "Stop returning more"
        static let answer = writeBack
        static let keep = returnMore
        static let kept = returning
        static let keptHint = "Notes marked Return more come back more often."
        static let readOn = "Read on"
        static let writtenToday = "Written today"
        static let familyProblem = "Your notes aren't reaching the family folder right now. Open Family to see why."
        static let saved = "Saved"
        static let continueDraft = "Continue your unfinished note"
        static func draftLine(_ when: String?, words: Int) -> String {
            let length = words == 1 ? "1 word" : "\(words) words"
            return when.map { "Last written \($0) · \(length)" } ?? length
        }
        static func privateDraftLine(_ when: String?) -> String {
            when.map { "Only me · last written \($0)" } ?? "Only me"
        }
        static func anniversaryPage(_ index: Int, of total: Int) -> String { "\(index) of \(total)" }
        static let earlierAnniversary = "Earlier year"
        static let laterAnniversary = "Later year"
        static let openReturned = "Opens this note so you can read it and any answers."
        static func yearComplete(_ year: Int) -> String {
            "\(year) is complete. Read it as they will, or save a backup copy for your papers."
        }
        static let yearCheckInDismiss = "Not now"
        static let discarded = "Note discarded"
        static let undoDiscard = "Undo discard"
        static let discardedAnnouncement = "Note discarded. Undo discard is on Today for ten seconds."
        static func lockOffer(_ method: String) -> String {
            "You can lock From My Father so it opens only with \(method)."
        }
        static let lockOfferNotNow = "Not now"
    }

    enum Write {
        static let editTitle = "Edit"
        static let save = "Save"
        static let cancel = "Cancel"
        static let forThem = "For my children"
        static let privateLabel = "Only me"
        static let audienceLabel = "Who this note is for"
        static let forThemHint = "Saved to your family folder in iCloud Drive."
        static let privateHint = "Kept out of the family folder. Only you can open it."
        static let promptPlaceholder = "Write here."
        static let titleOffer = "Give this one a title, if you like."
        static let titlePlaceholder = "Title"
        static let bodyLabel = "Your note"
        static let discardNote = "Discard this note?"
        static let discardAnswer = "Discard this answer?"
        static let discardChanges = "Discard your changes?"
        static let discard = "Discard"
        static let keepWriting = "Keep writing"
        static let privateDraftLocked = "Private writing you started is waiting. Unlock to bring it back. Anything you write now goes after it."
        static let lockedCover = "Your private writing is locked. Unlock to keep going."
        static let closeLocked = "Close for now"
        static let closeLockedNoKey = "This private writing can't be kept on the phone yet, so closing now loses it. Close anyway?"
        static let closeAnyway = "Close and lose it"
        static let scanPage = "Scan page"
        static let scanAgain = "Scan again"
        static let scanNotice = "Text from your scan added. Read it over before you save."
        static let dateWritten = "Date written"
        static let done = "Done"
        static let dateHint = "Dates after today can't be chosen."
        static let scanCamera = "Take a photo"
        static let scanPhotos = "Choose from Photos"
        static let scanCropTitle = "Crop to entry"
        static let scanCropHint = "Drag the corners around the entry you want."
        static let scanRotate = "Rotate"
        static let scanWholePage = "Whole page"
        static let scanHandleHint = "Swipe up to move it out, down to move it in."
        static let handleTopLeft = "Top left corner"
        static let handleTop = "Top edge"
        static let handleTopRight = "Top right corner"
        static let handleRight = "Right edge"
        static let handleBottomRight = "Bottom right corner"
        static let handleBottom = "Bottom edge"
        static let handleBottomLeft = "Bottom left corner"
        static let handleLeft = "Left edge"
        static let openSettings = "Open Settings"
        static let scanRead = "Read text"
        static let scanFailed = "The text on that page could not be read. Try another photo, or write the note yourself."
        static let cameraDenied = "From My Father needs the camera to photograph a journal page. You can turn the camera on in the Settings app."
    }

    enum Notes {
        static let title = "Notes"
        static let empty = "No notes yet."
        static let privateRow = "Private note"
        static let unlock = "Unlock private notes"
        static let lock = "Lock private notes"
        static let edit = "Edit"
        static let delete = "Delete"
        static let deleteConfirm = "Delete this note? You can undo it for ten seconds."
        static let edited = "Edited"
        static func answers(_ count: Int) -> String { count == 1 ? "1 answer" : "\(count) answers" }
        static let deleteWithAnswers = "Delete this note and its answers? You can undo it for ten seconds."
        static let noMatch = "No notes match."
        static let cannotOpen = "This private note can't be opened on this phone. Its key isn't here. The key may still arrive from iCloud Keychain, so delete it only if you're sure it never will."
        static let search = "Search notes"
        static let filterAll = "All"
        static let filterKept = "Returning"
        static let filterAnswered = "Answered"
        static let filterPrivate = "Only me"
        static let deleted = "Note deleted"
        static let deletedAnnouncement = "Note deleted. Undo is available for ten seconds."
        static let undo = "Undo"
        static let unlockPrivateNotes = "Unlock private notes"
        static let jumpToYear = "Jump to a year"
    }

    enum Tabs {
        static let today = "Today"
        static let notes = "Notes"
        static let family = "Family"
    }

    enum Answer {
        static let title = "Write back"
        static let save = "Save"
        static let hint = "Your answer goes under the note, with today's date."
        static let placeholder = "Answer yourself."
        static let privateNote = "Answers to a private note stay private."
        static func answered(_ date: String) -> String { "Answered \(date)" }
        static let answeringNow = "Answering now"
        static let label = "Your answer"
        static let deleteConfirm = "Delete this answer? You can undo it for ten seconds."
    }

    enum AppLock {
        static let locked = "From My Father is locked."
        static let unlock = "Unlock"
        static let reason = "Open From My Father and your private notes."
        static let turnOnReason = "Lock From My Father."
        static let heading = "Opening the app"
        static func body(_ method: String) -> String { "When the lock is on, From My Father asks for \(method) each time you open it. That also unlocks your private notes, until you leave the app." }
        static func turnOn(_ method: String) -> String { "Lock with \(method)" }
        static let isOn = "The lock is on."
        static let turnOff = "Turn off the lock"
        static let noPasscode = "This phone has no passcode, so From My Father can't stay locked. Set a passcode in the Settings app to use the lock."
        static let noPasscodeToTurnOn = "Set a passcode for this phone in the Settings app first, then turn on the lock."
        static func welcomeOffer(_ method: String) -> String { "You can lock the app so it opens only with \(method)." }
    }

    enum Settings {
        static let title = "Settings"
        static let open = "Settings"
        static let lockHeading = "App lock"
        static let nameHeading = "Your name on the notes"
        static let backupHeading = "Backup and export"
        static let backupBody = "Save a ZIP of the family files and the booklet, so a copy can live on a drive beyond Apple's three-year Legacy Contact window."
        static let saveBackup = "Save Backup ZIP"
        static let backupFailed = "The backup could not be made. Your notes are still in the app. Try again."
        static let done = "Done"
    }

    enum Widget {
        static let displayName = "From My Father"
        static let description = "Today's returned note, or a quiet lock when the app lock is on."
    }

    enum Private {
        static let reason = "Unlock your private notes."
        static let cancel = "Not now"
        static let noPasscode = "Set a passcode for this phone in the Settings app to unlock private notes."
        static let keyMissing = "Your private notes can't be opened on this phone yet. Their key comes from iCloud Keychain: check that it is on in Settings, under your name, then iCloud. It can take a while to arrive after iCloud Keychain is turned on."
    }

    enum Family {
        static let title = "Family"
        static let lead = "Your notes marked For my children are copied, as plain text, to a folder your family can open without this app."
        static let preview = "Read it as they will"
        static let previewHint = "Opens the Read this first file and this year's notes, exactly as your family will find them."
        static let printBook = "Print or Save Book PDF"
        static let printBookHint = "Makes a booklet of notes marked For my children, with the Read this first preface, then lets you print it or save it as a PDF."
        static let printChoice = "Print"
        static let savePDFChoice = "Save PDF"
        static let saveBackup = "Save Backup ZIP"
        static let saveBackupHint = "Saves the Read this first file, every yearly notes file, and the booklet as one ZIP."
        static let statusCard = "Family folder status"
        static func synced(_ count: Int) -> String {
            count == 1 ? "1 note for your children" : "\(count) notes for your children"
        }
        static let syncedToiCloud = "Synced to iCloud Drive"
        static let syncedLocal = "On this phone only"
        static let whereHeading = "Where they are"
        static let whereBody = "In the Files app, under iCloud Drive, in the folder named From My Father. There is one file for each year, and a file called Read this first."
        static let whereBodyLocal = "Right now they are only on this phone, in the Files app under On My iPhone, in the folder named From My Father. Turn on iCloud Drive so they reach your iCloud account, where your family can get them."
        static let legacyHeading = "Set up a Legacy Contact"
        static let legacyDoneHeading = "How your family gets them"
        static let legacyBody = "Add a Legacy Contact in the Settings app. After your death, that person can ask Apple for access to your iCloud data, including this folder. Keep a copy of the access key with your will or estate papers. Access lasts three years once Apple approves it, so tell that person to save the folder somewhere of their own."
        static let legacyStep1 = "Open the Settings app and tap your name."
        static let legacyStep2 = "Tap Sign-In & Security, then Legacy Contact."
        static let legacyStep3 = "Add the person you trust, and keep the access key with your will."
        static let notYet = "Not yet"
        static let legacyMarkDone = "I've added a Legacy Contact"
        static let legacyDone = "You've added a Legacy Contact."
        static let legacyUndo = "Not yet"
        static let privateHeading = "What stays private"
        static let privateBody = "Notes marked Only me are not copied to the folder, and a note you change to Only me leaves it at the next copy. Their key is kept in your iCloud Keychain, which Legacy Contacts cannot open."
        static let printHeading = "A copy they can hold"
        static let printBody = "The yearly files can be printed or kept on a drive with your papers. Plain text will still open decades from now. Print or Save Book PDF makes a typeset booklet of the same notes."
        static let statusHeading = "The family copy"
        static let saveNow = "Copy now"
        static let nameLabel = "Name on the notes"
        static let lockAndName = "App Lock & Your Name"
        static let never = "Not copied yet."
        static func copied(_ when: String) -> String { "Copied to iCloud Drive \(when)." }
        static func copiedLocal(_ when: String) -> String { "Copied \(when), but only to this phone. iCloud Drive is off, so your family could not reach these files. Turn on iCloud Drive in Settings." }
        static func failed(_ when: String) -> String { "The last copy failed \(when). Your notes are safe in the app. Tap Copy now to try again." }
        static let otherNotebook = "The From My Father folder in iCloud Drive holds notes from an earlier notebook, perhaps from before the app was reinstalled. They won't be changed or removed, so nothing new is being copied yet. Your notes are safe in the app."
        static let keepBoth = "Keep both"
        static let keepBothHint = "The earlier files stay exactly as they are. This notebook is copied into its own folder inside From My Father."
        static let checking = "Checking the From My Father folder in iCloud Drive before the first copy. This can take a minute after installing. Tap Copy now to check again. If it stays like this, Keep both copies this notebook into a folder of its own."
        static func folderName(_ name: String) -> String { "This notebook is copied into the folder named \u{201C}\(name)\u{201D}, inside the From My Father folder." }
        static let bookFileName = "From My Father.pdf"
        static let readThisFirst = "Read this first"
    }

    enum Errors {
        static let cannotRead = "From My Father could not read your notebook. Nothing has been changed. Restart the app, and if this stays, get help at frommyfather.tangomike.app."
        static let newerSchema = "Your notebook was saved by a newer version of From My Father. Update the app to read it. Nothing has been changed."
        static let cannotSave = "That note could not be saved. Your writing is still here. Try Save again."
        static let cannotSeal = "That private note could not be locked, so it was not saved. Check that iCloud Keychain is on, then try again."
        static let keyWaiting = "The key for your private notes isn't on this phone, so this private note was not saved. It comes from iCloud Keychain: check that it is on in Settings, under your name, then iCloud. It can take a while to arrive after iCloud Keychain is turned on. Notes For my children can still be saved."
        static let keyMismatch = "This phone has a different key from the one your private notes were locked with, so this private note was not saved. Nothing was changed. Check that you are signed in to the same Apple Account with iCloud Keychain on."
        static let cannotDelete = "That note could not be deleted. Nothing was changed. Try again."
        static let recovered = "Your notebook file could not be read, so From My Father opened its second copy. The unreadable file was kept aside, not deleted. Check that your latest notes are here."
        static let ok = "OK"
    }
}
