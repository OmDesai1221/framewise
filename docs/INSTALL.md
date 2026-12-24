# Install Framewise on your iPhone

It costs nothing. No App Store, TestFlight or paid membership. The project already includes the iOS 17 target, permissions, icon and tests.

## First time

1. **Install Xcode** 16 or newer from the Mac App Store. It must support the iOS version on your iPhone, so use the newest one your macOS allows. Open it once and install the iOS platform when asked.
2. **Get the code** somewhere iCloud doesn't sync: `git clone https://github.com/OmDesai1221/framewise.git`. Then open `Framewise.xcodeproj`.
3. **Add your Apple Account** in Xcode's settings, under Accounts. A free account is enough.
4. **Set up signing:** click the blue Framewise icon in the sidebar, then target **Framewise > Signing & Capabilities**. Choose **your name (Personal Team)** and change the bundle identifier to your own, such as `com.yourname.framewise`.
5. **Connect your iPhone:**
   - **By cable:** plug it in, unlock it and tap **Trust**.
   - **Over Wi-Fi** (Xcode 27 and iOS 27 or later): put both on the same Wi-Fi. In Xcode's destination menu choose **Manage Devices**, then **+ > Pair Nearby Device**, and follow the steps on both screens.
6. **Turn on Developer Mode** on the iPhone: Settings > Privacy & Security > Developer Mode. It restarts. The option appears only once pairing has started.
7. Pick your iPhone at the top of Xcode and press **⌘R**. The first time, Xcode copies support files from the phone, which can take 10 minutes or more over Wi-Fi.
8. If Xcode or the iPhone says the developer isn't trusted: Settings > General > VPN & Device Management > your Apple Account > **Trust**. This needs internet once.
9. Open Framewise and allow the camera.

## Every 7 days

Free signing lasts 7 days, and then the app won't open. To refresh it, open the project and press **⌘R** again.

**Don't delete the app first.** Installing over it keeps your photos. Deleting it deletes them, unless you turned on *Settings > Also save to Photos*.

## Free account limits

- 3 apps per device signed this way.
- 10 app identifiers per 7 days, so avoid changing the bundle identifier repeatedly.

Source: https://developer.apple.com/support/compare-memberships/

## Run the tests

Press **⌘U** with a Simulator selected.

## If something fails

Open a [bug report](https://github.com/OmDesai1221/framewise/issues/new/choose) with the first red error in full, plus your Xcode and iOS versions.
