# Levelset

An iPhone app for sharing where you're at. Create an energy scale or a custom
0–100 scale, add labels wherever you like, and move the slider to update it.
Share your code with someone so they can follow your scales and receive a push
notification when they change.

## Set up

1. Open `Levelset.xcodeproj` in Xcode 15 or later. Select your Apple developer
   team and change the example bundle identifier to a unique identifier.
2. Enable iCloud with CloudKit and Push Notifications for the app identifier.
   Create/select the matching `iCloud.<bundle identifier>` container. Automatic
   signing must provision both capabilities.
3. In CloudKit Console, create the public record type `LevelsetScale` with
   String fields `ownerCode` and `payload`. Add a **queryable** index on
   `ownerCode`. Allow authenticated users to create records, creators to write
   their records, and users to read them. Deploy the schema to production before
   distributing a production build.
4. Run on iPhones signed into iCloud. Allow notifications when following a code.
   Push delivery requires a correctly provisioned app and network connection;
   delivery timing is controlled by iOS and iCloud. Pull to refresh or reopen the
   app to fetch the latest values.

The share code and your scales are stored on the device; keep your code if you
want people to follow it. If the app is removed, its local data and code can be
lost. Scales are published to the CloudKit **public database**, not a private
sharing group: anyone with access to the app's public database may read them,
and share codes are not authentication. Do not put sensitive information in
scales or labels. Use “Sync my scales” to retry after an upload error.

## Build the iPhone app

On a Mac with Xcode installed, run:

```sh
./scripts/build-iphone.sh
```

The script builds the Release configuration for a generic iPhone device and
writes `Levelset.app` to `build/DerivedData/Build/Products/Release-iphoneos/`.
Pass `Debug` as the first argument to build a Debug app, or provide an output
directory as the second argument. By default, the app is built unsigned. To
enable automatic signing, set `DEVELOPMENT_TEAM` to your Apple developer team
ID before running the script. Change the example bundle identifier in Xcode
before signing.

The platform-independent scale model can be tested with `swift test`. Building
and testing the iPhone app requires Xcode and Apple signing capabilities.
