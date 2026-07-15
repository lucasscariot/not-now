# Not Now: Stop Impulse Buying — iOS App Specification for Codex

## 1. Product Summary

**App Store name:** Not Now: Stop Impulse Buying
**Home screen name:** Not Now
**Platform:** iOS first
**Primary purpose:** Help users avoid compulsive or impulsive purchases by forcing a cooling-off period before they decide whether to buy.

The app is a local-first impulse buying tracker. When a user wants to buy something, they capture the item inside the app instead of purchasing immediately. The app schedules a reminder after a selected cooldown window. Once the cooldown expires, the item becomes ready for decision. The user then marks it as either **Bought** or **Not Bought**. If the user decides not to buy, the app counts the item price as money saved.

If the user decides before the cooldown ends that they definitely do not want the item, they can mark it as **Not Bought** immediately. This is a decision, not deletion: the item stays in history, updates the Not Bought count, contributes to Saved when it has a price, and cancels the pending reminder.

The first implementation should be a native iOS MVP, free, offline-first, and without account creation or backend infrastructure.

---

## 2. Product Principles

1. **Fast capture**
   - The user must be able to add an impulse purchase in seconds.
   - The add flow should feel lighter than buying the item.

2. **Delay by default**
   - The app should not encourage immediate purchase decisions.
   - Newly created items always enter a waiting state.

3. **Local-first and private**
   - MVP data should stay on-device.
   - No account, backend, remote analytics, or tracking in the first version.

4. **Simple behavioral loop**
   - Capture item.
   - Wait.
   - Get reminded.
   - Decide.
   - Learn how much was saved.

5. **Free core utility**
   - The full core flow must work without a paywall.

---

## 3. Target Users

### Primary user
A person who frequently sees products online or in shops and wants to reduce impulse spending.

### User needs
- Save purchase ideas without buying immediately.
- Get reminded later when the initial impulse is weaker.
- Decide intentionally.
- Track how much money was not spent.
- Understand patterns behind purchase impulses.

---

## 4. MVP Scope

The MVP should include only the core loop:

- Create a purchase delay item.
- Enter title and optional price.
- Select a wait window.
- Schedule a local reminder.
- Show active waiting items.
- Move expired waiting items into “Ready for decision.”
- Let the user mark a waiting item as Not Bought before the wait window ends.
- Let the user mark an item as Bought or Not Bought.
- Track total Bought, Not Bought, Waiting, and Saved.
- Browse items by status.

No backend, no account, no iCloud sync, no browser extension, no price scraping, no monetisation, no onboarding paywall.

---

## 5. Recommended Technical Stack

- **Language:** Swift
- **UI:** SwiftUI
- **Persistence:** SwiftData
- **Notifications:** UserNotifications framework, local notifications only
- **Minimum iOS target:** iOS 17+
- **Architecture:** MVVM-style SwiftUI with simple services
- **Backend:** None for MVP
- **Auth:** None for MVP
- **Sync:** None for MVP
- **Analytics:** None for MVP

---

## 6. App Information Architecture

The app has two main tabs:

1. **Home**
   - Impulse buying summary
   - Cooling-off purchases
   - Entry point to add item
   - Entry point to settings, if included

2. **All Items**
   - Ready for decision
   - Waiting
   - Decided

Global actions:
- Plus button opens Pause a purchase flow.
- Bottom tab bar switches between Home and All Items.

---

## 7. Core Domains and Features

### Home Dashboard

- **Home Dashboard - Users can see an impulse buying overview**
- **Feature - Summary cards show four key counters: Waiting, Not Bought, Bought, and Saved.**

- **Home Dashboard - Users can see how many purchases are currently cooling down**
- **Feature - “Waiting” card displays the number of active delayed purchases and the label “cooling down.”**

- **Home Dashboard - Users can see how many purchases they rejected**
- **Feature - “Not Bought” card displays the number of items where the user decided not to buy and the label “decided no.”**

- **Home Dashboard - Users can see how many purchases they approved**
- **Feature - “Bought” card displays the number of items where the user decided to buy and the label “decided yes.”**

- **Home Dashboard - Users can see how much money they avoided spending**
- **Feature - “Saved” card displays the sum of prices for items marked Not Bought and the label “money not spent.”**

- **Home Dashboard - Users can view purchases currently cooling off**
- **Feature - A “Cooling-off” section lists active delayed items.**

- **Home Dashboard - Users can see an empty state when there are no purchases cooling off**
- **Feature - Empty state says “No impulse buys cooling off right now.”**

- **Home Dashboard - Users can add a purchase from the empty waiting state**
- **Feature - Empty state includes an “Add an item” button.**

### Pause a Purchase

- **Pause a Purchase - Users can create a new delayed purchase**
- **Feature - Creation screen is titled “Pause a purchase” with the subtitle “Save the impulse here before you spend.”**

- **Pause a Purchase - Users can enter what they want to buy**
- **Feature - Main input field uses placeholder “Item name.”**

- **Pause a Purchase - Users can optionally enter a price**
- **Feature - Price field accepts a numeric amount and displays currency, initially EUR.**

- **Pause a Purchase - Users can choose a delay window**
- **Feature - Wait window selector includes 24h, 5d, and 7d options.**

- **Pause a Purchase - Users can select a 24-hour delay**
- **Feature - 24h option is labelled “Tomorrow.”**

- **Pause a Purchase - Users can select a 5-day delay**
- **Feature - 5d option is labelled “This week.”**

- **Pause a Purchase - Users can select a 7-day delay**
- **Feature - 7d option is labelled “Next week.”**

- **Pause a Purchase - Users can see what notification timing will be used**
- **Feature - Helper text says “We’ll notify you in X to revisit this decision.”**

- **Pause a Purchase - Users can start the cooldown period**
- **Feature - Primary CTA says “Start cooldown.”**

- **Pause a Purchase - Users can go back without creating an item**
- **Feature - Back button appears at the top-left of the creation screen.**

### Waiting and Decision Flow

- **Purchase Delay - Users can delay buying an item instead of purchasing immediately**
- **Feature - Every new item enters a Waiting state with a `readyAt` date.**

- **Decision Flow - Users can revisit a purchase after the cooling-off period**
- **Feature - Expired waiting items appear in Ready for decision.**

- **Decision Flow - Users can mark an item as bought**
- **Feature - Marking an item as Bought moves it to Decided and increments the Bought count.**

- **Decision Flow - Users can mark an item as not bought**
- **Feature - Marking an item as Not Bought moves it to Decided and increments the Not Bought count.**

- **Decision Flow - Users can decide not to buy before the cooling-off period ends**
- **Feature - Waiting items include a “Decide not to buy” action that marks the item Not Bought immediately.**

- **Decision Flow - Early Not Bought decisions stay in the activity history**
- **Feature - An early Not Bought decision moves the item to Decided instead of deleting it.**

- **Savings Tracking - Users can track avoided spending**
- **Feature - When an item is marked Not Bought, its price contributes to the Saved total.**

### All Items

- **All Items - Users can view all purchase activity**
- **Feature - Screen is titled “Impulse log.”**

- **All Items - Users can see a global activity summary**
- **Feature - Header says “Everything paused and decided.”**

- **All Items - Users can understand the purpose of the all-items page**
- **Feature - Description says “Track impulse buys before they become spending.”**

- **All Items - Users can view purchases ready for decision**
- **Feature - Section titled “Ready for decision.”**

- **All Items - Users can see an empty state when nothing is ready**
- **Feature - Empty state says “Nothing ready for a decision yet.”**

- **All Items - Users can view purchases still waiting**
- **Feature - Section titled “Waiting.”**

- **All Items - Users can see an empty waiting state**
- **Feature - Empty state says “No impulse buys cooling off right now.”**

- **All Items - Users can view decided purchases**
- **Feature - Section titled “Decided.”**

- **All Items - Users can see an empty decided state**
- **Feature - Empty state says “Your decisions will show up here.”**

### Navigation

- **Navigation - Users can switch between Home and All Items**
- **Feature - Bottom tab bar includes Home and All Items.**

- **Navigation - Users can create a new purchase delay from the main screens**
- **Feature - A plus button opens the Pause a purchase flow.**

---

## 8. Post-MVP Features

These are intentionally out of MVP but should be considered when structuring the code.

### Useful Free App Scope

- **Pause a Purchase - Users can add an optional note**
- **Feature - Form includes “Add note (optional).”**

- **Pause a Purchase - Users can add an optional product link**
- **Feature - Form includes “Add link (optional).”**

- **Pause a Purchase - Users can add optional images**
- **Feature - Form includes “Add images (optional).”**

- **Pause a Purchase - Users can record why they want the item**
- **Feature - Section titled “What’s driving this?” appears below the wait window.**

- **Motivation Tracking - Users can label the impulse behind a purchase**
- **Feature - Motivation tags include options such as Just want it, Excited, FOMO, Discount, Replacement, Gift, and Work need.**

- **Item Detail - Users can review all information about a delayed purchase**
- **Feature - Item detail screen shows title, price, status, wait date, decision date, and later note/link/image/motivation.**

- **Item Detail - Users can edit an item before decision**
- **Feature - User can update title, price, delay window, note, link, image, or motivation.**

- **Item Detail - Users can delete an item**
- **Feature - User can remove an item and cancel its pending notification.**

### Standalone Product Scope

- **Browser Share - Users can save products from Safari or another browser**
- **Feature - App supports an iOS Share Extension.**

- **Browser Share - Users get prefilled purchase details**
- **Feature - App attempts to extract URL, title, image, and optional price from a shared product page.**

- **Currency - Users can store prices in a selected currency**
- **Feature - Price input displays currency symbol and currency code.**

- **Currency - Users can calculate savings in the active currency**
- **Feature - Dashboard totals convert item prices into the user’s main currency using cached reference rates.**
- **Feature - Converted totals are marked as approximate and fall back to native-currency totals when rates are unavailable.**

- **Settings - Users can configure their main currency**
- **Feature - Main currency is used by default for new items and as the reporting currency for dashboard totals.**

- **Settings - Users can configure default delay options**
- **Feature - User can define preferred wait windows such as 24h, 5d, 7d, 14d, and 30d.**

- **Settings - Users can configure notification behavior**
- **Feature - User can enable reminders, disable reminders, or choose reminder time of day.**

- **Sync - Users can access items across Apple devices**
- **Feature - App syncs through iCloud / CloudKit in a later release.**

---

## 9. Data Model

### PurchaseStatus

The item status should be represented as an enum.

```swift
enum PurchaseStatus: String, Codable, CaseIterable {
    case waiting
    case readyForDecision
    case bought
    case notBought
}
```

### WaitOption

The wait duration should be represented as a structured enum or model.

```swift
enum WaitOption: String, Codable, CaseIterable, Identifiable {
    case twentyFourHours
    case fiveDays
    case sevenDays

    var id: String { rawValue }

    var title: String {
        switch self {
        case .twentyFourHours: return "24h"
        case .fiveDays: return "5d"
        case .sevenDays: return "7d"
        }
    }

    var subtitle: String {
        switch self {
        case .twentyFourHours: return "Tomorrow"
        case .fiveDays: return "This week"
        case .sevenDays: return "Next week"
        }
    }

    var timeInterval: TimeInterval {
        switch self {
        case .twentyFourHours: return 24 * 60 * 60
        case .fiveDays: return 5 * 24 * 60 * 60
        case .sevenDays: return 7 * 24 * 60 * 60
        }
    }
}
```

### PurchaseItem

Use SwiftData for persistence.

```swift
@Model
final class PurchaseItem {
    var id: UUID
    var title: String
    var price: Decimal?
    var currencyCode: String
    var statusRawValue: String
    var waitOptionRawValue: String
    var createdAt: Date
    var readyAt: Date
    var decidedAt: Date?
    var notificationIdentifier: String?

    // Post-MVP fields, nullable from the start if useful:
    var note: String?
    var productURLString: String?
    var imageFileNames: [String]
    var motivationTags: [String]
    var decisionNote: String?

    init(
        id: UUID = UUID(),
        title: String,
        price: Decimal?,
        currencyCode: String = "EUR",
        status: PurchaseStatus = .waiting,
        waitOption: WaitOption,
        createdAt: Date = Date(),
        readyAt: Date,
        decidedAt: Date? = nil,
        notificationIdentifier: String? = nil,
        note: String? = nil,
        productURLString: String? = nil,
        imageFileNames: [String] = [],
        motivationTags: [String] = [],
        decisionNote: String? = nil
    ) {
        self.id = id
        self.title = title
        self.price = price
        self.currencyCode = currencyCode
        self.statusRawValue = status.rawValue
        self.waitOptionRawValue = waitOption.rawValue
        self.createdAt = createdAt
        self.readyAt = readyAt
        self.decidedAt = decidedAt
        self.notificationIdentifier = notificationIdentifier
        self.note = note
        self.productURLString = productURLString
        self.imageFileNames = imageFileNames
        self.motivationTags = motivationTags
        self.decisionNote = decisionNote
    }

    var status: PurchaseStatus {
        get { PurchaseStatus(rawValue: statusRawValue) ?? .waiting }
        set { statusRawValue = newValue.rawValue }
    }

    var waitOption: WaitOption {
        get { WaitOption(rawValue: waitOptionRawValue) ?? .fiveDays }
        set { waitOptionRawValue = newValue.rawValue }
    }
}
```

If SwiftData has issues with `Decimal` or arrays in the chosen project setup, use storage-safe alternatives:
- Store price as `Int?` in minor units, e.g. cents.
- Store arrays as JSON-encoded `Data` or split into related models.

Preferred for MVP:
- `priceMinorUnits: Int?`
- `currencyCode: String`

This avoids floating-point money issues.

### Recommended MVP Money Model

```swift
var priceMinorUnits: Int?
var currencyCode: String // default "EUR"
```

Example:
- €12.99 = 1299
- €0.00 = 0
- nil = no price entered

---

## 10. Business Logic

### Creating an item

When the user taps “Start cooldown”:

1. Validate title is not empty after trimming whitespace.
2. Parse optional price.
3. Determine selected wait option.
4. Create `readyAt = now + waitOption.timeInterval`.
5. Create `PurchaseItem`.
6. Save item to SwiftData.
7. Request notification permission if needed.
8. Schedule local notification for `readyAt`.
9. Store notification identifier on item.
10. Navigate back to Home or All Items.

### Updating item readiness

Items should become ready when `readyAt <= now`.

Implementation options:
- On app launch, call a service that scans waiting items and marks expired ones as `readyForDecision`.
- On Home appear, scan and update.
- On All Items appear, scan and update.
- When user opens from a notification, update first.

Pseudo-logic:

```swift
for item in items where item.status == .waiting {
    if item.readyAt <= Date() {
        item.status = .readyForDecision
    }
}
```

### Marking as Bought

When the user marks an item as Bought:

1. Set `status = .bought`.
2. Set `decidedAt = Date()`.
3. Cancel pending notification if any.
4. Save.

### Marking as Not Bought

When the user marks an item as Not Bought:

1. Set `status = .notBought`.
2. Set `decidedAt = Date()`.
3. Cancel pending notification if any.
4. Save.
5. The item price is included in Saved total.

This action is allowed while the item is still waiting. Early Not Bought uses the same status transition, keeps the item in Decided/history, and cancels the pending reminder. Early Bought is not allowed; buying decisions should wait until the item is ready for decision.

### Saved amount

Saved amount is calculated dynamically:

```swift
sum(priceMinorUnits) where status == .notBought
```

If price is nil, item contributes 0.

### Waiting count

Waiting count:

```swift
count where status == .waiting && readyAt > now
```

### Ready for decision count

Ready count:

```swift
count where status == .readyForDecision || (status == .waiting && readyAt <= now)
```

The app should normalise expired waiting items into `readyForDecision` before rendering.

---

## 11. Notification Requirements

### Permission

- Request permission when the user first creates an item requiring a reminder.
- If permission is denied, still create the item.
- Show a non-blocking message explaining that reminders are disabled.
- The app remains usable without notification permission.

### Notification content

For MVP:

- Title: `Still want to buy this?`
- Body: `Your cooldown is over for “[item title]”. Time to decide.`
- Sound: default
- Trigger: exact `readyAt` date as a calendar trigger
- Payload: item ID

### Notification tap behavior

When the user taps the notification:
- Open the app.
- Navigate to the related item detail if implemented.
- If item detail is not implemented yet, open All Items with the item visible in Ready for decision.

---

## 12. UI Requirements

### Visual direction

The screenshots show:
- Dark mode first
- Rounded cards
- Soft gradients
- Large typography
- Bottom pill tab bar
- Floating circular icon buttons
- Blue accent color
- Card-based empty states

The implementation does not need to perfectly copy the screenshots, but should preserve:
- Clear hierarchy
- Fast capture
- Friendly but minimal UI
- Dark mode support
- Good empty states

### Home Screen Layout

Top area:
- Time/status bar handled by iOS.
- Top navigation row:
  - Left: settings gear button
  - Center: title “Not Now”
  - Right: plus button

Summary card:
- Section label: “Impulse buying summary”
- Four stat cards:
  - Waiting
  - Not Bought
  - Bought
  - Saved

Feature card:
- Optional post-MVP.
- MVP can omit.

Cooling-off:
- Section title: “Cooling-off”
- If empty:
  - Text: “No impulse buys cooling off right now.”
  - Button: “Pause a purchase”
- If not empty:
  - Show list of waiting item cards:
    - Title
    - Price if available
    - Time remaining
    - Ready date

### Pause a Purchase Screen Layout

Header:
- Back button
- Title: “Pause a purchase”
- Subtitle: “Save the impulse here before you spend.”

Create card:
- Label: “What are you tempted to buy?”
- Text input:
  - Placeholder: “Item name”
- Price input:
  - Label: “Price (optional)”
  - Numeric keyboard
  - Currency suffix: “€ EUR” for MVP

Optional rows:
- MVP can hide these or show disabled placeholders:
  - Add note
  - Add link
  - Add images
- Better: omit until implemented.

Wait window card:
- Label: “Wait window”
- Horizontal selector:
  - 24h / Tomorrow
  - 5d / This week
  - 7d / Next week
- Helper text:
  - `We'll notify you in [selected duration] to revisit this decision.`

Primary CTA:
- Sticky bottom button:
  - “Start cooldown”
- Disabled until title is non-empty.

### All Items Screen Layout

Header:
- Center title: “Impulse log”
- Right plus button

Intro:
- Label: “All activity”
- Title: “Everything paused and decided.”
- Subtitle: “Track impulse buys before they become spending.”

Sections:
1. Ready for decision
2. Waiting
3. Decided

Each section:
- If empty, show rounded empty state card.
- If populated, show item cards.

### Item Card Layout

Minimum fields:
- Title
- Price if available
- Status
- Time remaining or decision date

Waiting item:
- Show `Ready in X` or `Ready on [date]`
- Show action:
  - Decide not to buy

Ready item:
- Show actions:
  - Bought
  - Not Bought

Decided item:
- Show decision:
  - Bought
  - Not Bought
- Show decided date
- If Not Bought and price exists, optionally show saved amount

---

## 13. Accessibility Requirements

- Support Dynamic Type where reasonable.
- Buttons must have clear accessibility labels.
- Icons must not be the only way to understand actions.
- Text contrast must be sufficient in dark and light mode.
- The main add flow must be usable with VoiceOver.
- Tap targets should be at least 44x44 points.

---

## 14. Error and Edge Case Handling

### Empty title
- Do not allow saving.
- Disable “Start cooldown.”
- Trim whitespace.

### Invalid price
- Accept only valid numeric input.
- Allow empty price.
- Do not allow negative price.
- Internally store price in minor units.

### Notification denied
- Save item anyway.
- Show soft warning:
  - “Item saved. Notifications are disabled, so you won’t get a reminder.”

### App opened after several days
- On launch, scan waiting items.
- Move all expired waiting items to Ready for decision.

### Price missing
- Saved amount contribution is 0.
- Item can still be marked Not Bought.

### Deleted item
- Cancel pending notification.

### Early Not Bought decision
- Cancel pending notification.
- Keep the item in Decided/history.
- Include the item in Not Bought and Saved totals.

### Time zone changes
- Use absolute dates for `readyAt`.
- Notifications should fire based on the stored date.

---

## 15. Suggested File Structure

```text
NotYet/
  App/
    NotYetApp.swift
    AppRouter.swift

  Models/
    PurchaseItem.swift
    PurchaseStatus.swift
    WaitOption.swift

  Services/
    PurchaseItemService.swift
    NotificationService.swift
    ReadinessService.swift
    MoneyFormatter.swift

  Views/
    Home/
      HomeView.swift
      SummaryCardView.swift
      WaitingPurchasesView.swift

    NewPurchase/
      NewPurchaseView.swift
      WaitOptionPicker.swift
      PriceInputView.swift

    AllItems/
      AllItemsView.swift
      ItemSectionView.swift
      PurchaseItemCard.swift

    ItemDetail/
      ItemDetailView.swift

    Shared/
      PrimaryButton.swift
      EmptyStateCard.swift
      IconButton.swift
      CardContainer.swift

  Theme/
    AppTheme.swift
    Spacing.swift
    Typography.swift

  Utilities/
    DateFormatting.swift
    PriceParsing.swift
```

---

## 16. Services

### PurchaseItemService

Responsibilities:
- Create item.
- Update item.
- Mark bought.
- Mark not bought.
- Delete item.
- Calculate summary metrics.

Suggested API:

```swift
final class PurchaseItemService {
    func createItem(title: String, priceMinorUnits: Int?, currencyCode: String, waitOption: WaitOption) throws -> PurchaseItem
    func markBought(_ item: PurchaseItem) throws
    func markNotBought(_ item: PurchaseItem) throws
    func delete(_ item: PurchaseItem) throws
}
```

### NotificationService

Responsibilities:
- Request permission.
- Schedule local notification.
- Cancel local notification.
- Handle notification tap.

Suggested API:

```swift
final class NotificationService {
    func requestPermissionIfNeeded() async -> Bool
    func scheduleReminder(for item: PurchaseItem) async throws -> String
    func cancelReminder(identifier: String)
}
```

### ReadinessService

Responsibilities:
- Convert expired waiting items to ready state.

Suggested API:

```swift
final class ReadinessService {
    func updateReadiness(for items: [PurchaseItem]) throws
}
```

### MoneyFormatter

Responsibilities:
- Format minor-unit prices for display.
- Parse user input into minor units.

Suggested API:

```swift
struct MoneyFormatter {
    func format(minorUnits: Int?, currencyCode: String) -> String
    func parseToMinorUnits(_ input: String) -> Int?
}
```

---

## 17. Summary Metrics

Create a computed summary model:

```swift
struct PurchaseSummary {
    let waitingCount: Int
    let readyCount: Int
    let boughtCount: Int
    let notBoughtCount: Int
    let savedMinorUnits: Int
    let currencyCode: String
}
```

Rules:
- `waitingCount`: items with status waiting and readyAt > now.
- `readyCount`: items with status readyForDecision.
- `boughtCount`: items with status bought.
- `notBoughtCount`: items with status notBought.
- `savedMinorUnits`: sum of priceMinorUnits for notBought items.

For MVP, assume one currency: EUR.

---

## 18. Acceptance Criteria

### Creating a purchase

- Given the user enters a valid title
- And optionally enters a valid price
- And selects a wait window
- When they tap “Start cooldown”
- Then a purchase item is saved
- And the item appears in Waiting
- And a local notification is scheduled if permission is granted

### Empty title validation

- Given the title field is empty
- When the user views the Pause a Purchase screen
- Then the “Start cooldown” button is disabled

### Waiting state

- Given an item has a future `readyAt`
- When the user opens Home
- Then the item appears under Cooling-off

### Ready state

- Given an item has `readyAt <= now`
- When the user opens the app
- Then the item appears under Ready for decision

### Bought decision

- Given an item is ready for decision
- When the user marks it as Bought
- Then the item moves to Decided
- And the Bought count increases by 1
- And the Saved amount does not increase

### Not Bought decision

- Given an item is ready for decision
- And the item has a price of €50
- When the user marks it as Not Bought
- Then the item moves to Decided
- And the Not Bought count increases by 1
- And the Saved amount increases by €50

### Early Not Bought decision

- Given an item is still waiting
- And the item has a price of €50
- When the user marks it as Not Bought before `readyAt`
- Then the item moves to Decided
- And the pending notification is cancelled
- And the Not Bought count increases by 1
- And the Saved amount increases by €50

### Missing price

- Given an item has no price
- When it is marked Not Bought
- Then the Not Bought count increases
- And the Saved amount does not increase

### Notification denied

- Given notification permission is denied
- When the user creates an item
- Then the item is still saved
- And the app does not crash
- And the user sees a non-blocking warning

---

## 19. Testing Requirements

### Unit tests

Test:
- Price parsing.
- Price formatting.
- Wait option date calculation.
- Saved amount calculation.
- Status transitions.
- Expired waiting item readiness update.
- Empty title validation.
- Notification identifier persistence.

### UI tests

Test:
- Add item flow.
- Empty Home state.
- Waiting item appears after creation.
- Ready item appears after simulated expiry.
- Mark Bought flow.
- Mark Not Bought flow.
- Mark Not Bought before the wait window ends.
- All Items grouping.

### Manual tests

Test:
- App cold launch.
- App background and foreground.
- Notification permission allowed.
- Notification permission denied.
- Local notification tap.
- Dark mode.
- Light mode.
- Larger text sizes.
- Device rotation, if supported.
- Small iPhone screen.

---

## 20. Non-Goals for MVP

Do not build in the first version:

- User accounts
- Backend API
- Cloud sync
- iCloud sync
- Browser share extension
- Price scraping
- Product metadata extraction
- Subscriptions
- Payment system
- Social sharing
- AI recommendations
- Import/export
- Widgets
- Apple Watch app
- Mac app
- Complex analytics
- Multi-currency conversion

---

## 21. Implementation Plan

### Phase 1 — Project setup

1. Create native iOS SwiftUI project.
2. Set minimum deployment target to iOS 17.
3. Add SwiftData model container.
4. Create app theme primitives.
5. Create tab navigation.

### Phase 2 — Data model

1. Add `PurchaseItem`.
2. Add `PurchaseStatus`.
3. Add `WaitOption`.
4. Add price storage in minor units.
5. Add computed helpers for status and display.

### Phase 3 — Pause a Purchase flow

1. Build Pause a Purchase screen.
2. Add title input.
3. Add optional price input.
4. Add wait option picker.
5. Add Start Cooldown CTA.
6. Validate title.
7. Save item to SwiftData.

### Phase 4 — Notifications

1. Add NotificationService.
2. Request permission.
3. Schedule notification on item creation.
4. Store notification identifier.
5. Cancel notification on decision or deletion.

### Phase 5 — Home

1. Build summary section.
2. Build Cooling-off section.
3. Add empty state.
4. Add Add Item button.
5. Calculate summary metrics.

### Phase 6 — All Items

1. Build Ready for decision section.
2. Build Waiting section.
3. Build Decided section.
4. Add empty states.
5. Add item cards.
6. Add decision actions.

### Phase 7 — Readiness updates

1. Add ReadinessService.
2. Run readiness update on app launch.
3. Run readiness update when Home appears.
4. Run readiness update when All Items appears.

### Phase 8 — Polish and QA

1. Improve UI spacing and card styling.
2. Add accessibility labels.
3. Add unit tests.
4. Add UI smoke tests.
5. Test local notifications.
6. Test on small and large iPhones.

---

## 22. UI Copy

### Home

- Screen title: `Not Now`
- Summary label: `Impulse buying summary`
- Waiting card: `WAITING` / `cooling down`
- Not Bought card: `NOT BOUGHT` / `decided no`
- Bought card: `BOUGHT` / `decided yes`
- Saved card: `SAVED` / `money not spent`
- Waiting section: `Cooling-off`
- Empty waiting: `No impulse buys cooling off right now.`
- Empty button: `Pause a purchase`

### Pause a Purchase

- Title: `Pause a purchase`
- Subtitle: `Save the impulse here before you spend.`
- Card label: `What are you tempted to buy?`
- Title placeholder: `Item name`
- Price label: `Price (optional)`
- Wait section: `Wait window`
- Wait helper: `We'll notify you in {duration} to revisit this decision.`
- CTA: `Start cooldown`

### All Items

- Screen title: `Impulse log`
- Label: `All activity`
- Title: `Everything paused and decided.`
- Subtitle: `Track impulse buys before they become spending.`
- Section: `Ready for decision`
- Empty: `Nothing ready for a decision yet.`
- Section: `Waiting`
- Empty: `No impulse buys cooling off right now.`
- Section: `Decided`
- Empty: `Your decisions will show up here.`

### Decision actions

- Bought button: `Bought`
- Not Bought button: `Not Bought`
- Optional confirmation copy:
  - Bought: `Marked as bought.`
  - Not Bought: `Nice. This amount was added to your saved total.`

---

## 23. Design Tokens

Use these as approximate values, not strict requirements.

```swift
enum AppSpacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
}

enum AppRadius {
    static let card: CGFloat = 28
    static let button: CGFloat = 22
    static let pill: CGFloat = 999
}

enum AppOpacity {
    static let secondaryText: Double = 0.68
    static let cardBackground: Double = 0.12
    static let cardStroke: Double = 0.12
}
```

Visual behavior:
- Prefer system fonts.
- Support dark and light mode.
- Use system blue as default accent.
- Use rounded cards.
- Avoid custom fonts for MVP.
- Avoid excessive animation.

---

## 24. Future Architecture Considerations

Structure the app so these can be added later without rewriting the core:

1. **Share Extension**
   - Keep creation logic in a reusable service.
   - Do not hardcode item creation inside one view.

2. **iCloud Sync**
   - Keep model clean and migration-friendly.
   - Avoid storing large images directly in SwiftData.

3. **Multi-currency**
   - Store `currencyCode` per item from day one.
   - Use minor units instead of floating-point values.

4. **Images**
   - Store image files separately.
   - Persist file names or identifiers.

5. **Motivation tags**
   - Keep optional array field or related model ready for later.

6. **Settings**
   - Keep default currency and default delay options in `AppStorage`.

---

## 25. Codex Instructions

When implementing this project:

1. Prioritise the MVP flow over visual perfection.
2. Use native SwiftUI and SwiftData.
3. Keep the app local-first.
4. Do not add external dependencies unless absolutely necessary.
5. Do not add backend, auth, or analytics.
6. Keep services small and testable.
7. Write code that is clear enough for an indie developer to maintain.
8. Include comments only where the logic is non-obvious.
9. Preserve the product language listed in the UI Copy section.
10. Make conservative technical choices.
11. Prefer working software over over-engineered abstractions.
12. Add TODO comments for post-MVP features instead of implementing them prematurely.

---

## 26. Expected Output

Codex should produce:

- A working iOS SwiftUI project.
- SwiftData persistence.
- Local notification scheduling.
- Home screen.
- Pause a Purchase screen.
- All Items screen.
- Purchase status transitions.
- Summary metrics.
- Empty states.
- Basic accessibility labels.
- Unit tests for core business logic where practical.

The final result should be installable on an iPhone simulator and usable without any backend or account.
