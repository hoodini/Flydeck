# FoldRemote guide

- [Prepare the Mac](#prepare-the-mac)
- [Connect](#connect)
- [Trackpad](#trackpad)
- [Keyboard and shortcuts](#keyboard-and-shortcuts)
- [Write or dictate text](#write-or-dictate-text)
- [Picture and layout](#picture-and-layout)
- [iPhone Duo](#iphone-duo)
- [Lock and unlock](#lock-and-unlock)
- [Away from home](#away-from-home)
- [Settings](#settings)
- [When something does not work](#when-something-does-not-work)

## Prepare the Mac

1. Open **System Settings > General > Sharing**.
2. Turn on **Screen Sharing**.
3. Click the **i** beside it and check that your user is allowed.

Nothing else is needed. A sleeping Mac does not answer, so for long sessions keep it on power and stop it from sleeping.

## Connect

<img src="images/home.jpg" width="280" alt="Home screen">

1. Put the iPhone on the same Wi-Fi as the Mac. The first time, iOS asks to allow access to the local network: allow it.
2. Your Mac appears under **Found on this Wi-Fi**. Tap **Add**. If it does not appear, tap **+** and type its address.
3. Fill in the **Mac user name** and **Mac password**: the ones you use to sign in to the Mac, not your Apple Account.
   The short user name is the name of your home folder.
4. Tap **Save**, then **Connect**.

Say "Connect to my Mac with FoldRemote" to Siri to open the Mac you used last.

## Trackpad

<img src="images/trackpad.jpg" width="280" alt="Trackpad">

| On the trackpad | On the Mac |
|---|---|
| Slide one finger | Move the pointer |
| Tap | Click |
| Tap with two fingers | Right click |
| Hold for a moment, then slide | Drag |
| Slide two fingers | Scroll |
| Pinch | Zoom the picture, only on your phone |
| Three fingers up | Mission Control |
| Three fingers down | Windows of the current app |
| Three fingers left or right | Other desktop |
| Tap with three fingers | Middle click |
| Four fingers left or right | Walk through open apps; lift to choose |

## Keyboard and shortcuts

<img src="images/session.jpg" width="280" alt="Mac keyboard"> <img src="images/actions.jpg" width="280" alt="Mac actions">

- **Mac keyboard:** the keyboard button shows a full Mac keyboard under the picture.
- **iPhone keyboard:** the text button opens the keyboard you know from iOS.
- **Command, Option, Control, Shift:** tap one and it is used for the next key. Tap it twice and it stays on. You can also
  hold it and tap another key, like on a real keyboard.
- **Lang** switches the typing language on the Mac. If it opens Spotlight instead, choose the other keys in
  **Settings > Keyboard**.
- **Mac actions** has Mission Control, Spotlight, undo, screenshots and more.

## Write or dictate text

<img src="images/compose.jpg" width="280" alt="Write or dictate text">

Open **Mac actions > Write or dictate text**. Type, or tap the microphone on the iOS keyboard, check the sentence and send
it. Turn on **Press Return after the text** for chats and terminals.

**Type iPhone clipboard**, in the same menu, types what you copied on the iPhone.

## Picture and layout

<img src="images/zoom.jpg" width="280" alt="Zoom"> <img src="images/controls.jpg" width="280" alt="Keyboard only">

The magnifier menu has:

- **Fit whole screen**, **Zoom 2x** and **Zoom 3.5x**. The picture follows the pointer.
- **Show the Mac screen:** turn it off to use the phone only as a keyboard and trackpad.
- **Layout:** Automatic, Screen + trackpad, or Full screen.

## iPhone Duo

![Poses](images/poses.jpg)

- **Closed:** works like any iPhone.
- **Half folded, like a laptop:** the Mac above, keyboard and trackpad below.
- **Half folded, like a book:** the Mac on one side, the trackpad on the other.
- **Open:** everything is larger.

The layout changes by itself when you fold.

## Lock and unlock

The lock menu can lock the Mac, or unlock it by typing your saved password after Face ID or Touch ID. **Release all keys**
helps if the Mac behaves as if a key is held down.

Like everything you type, the password used for **Unlock Mac** is sent without encryption. Use it only on a network you trust.

## Away from home

Never open port 5900 on your router: anyone on the internet could then try to get in, and your picture and keys would
travel in the open.

Use a VPN. With Tailscale, for example: install it on the Mac and on the iPhone, sign in to both with the same account,
and add the Mac in FoldRemote with the address Tailscale gives it.

## Settings

| Setting | What it does |
|---|---|
| Pointer speed | Slower or faster pointer |
| Natural scrolling | The direction of scrolling |
| Tap feedback | A light tap in your hand on every click |
| Tap directly on the Mac picture | Touch a button in the picture to click it |
| Switch language with | The keys your Mac uses to change language |
| Connect when the app opens | Opens the Mac you used last |
| Require Face ID / Touch ID | Locks the app |
| Lock the Mac when I disconnect | Locks the Mac's screen when you leave |
| Share clipboard with the Mac | Copy on one, paste on the other |

## When something does not work

| You see | Try |
|---|---|
| The Mac refused the login | Check the user name and password, and that this user is allowed under Screen Sharing. |
| The Mac is not in the list | Same Wi-Fi? Screen Sharing on? Then iPhone Settings > Privacy & Security > Local Network > FoldRemote. Guest networks often block this. |
| It worked and now it does not | The Mac may be asleep or may have a new address. |
| The picture is slow | Move closer to the router. A cable from the Mac to the router helps. |
| No sound | Screen Sharing in this version carries only picture, keys and pointer. See the [roadmap](../ROADMAP.md). |

Still stuck? See [SUPPORT.md](../SUPPORT.md).
