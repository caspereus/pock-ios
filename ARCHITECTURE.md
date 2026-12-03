# Pock Architecture

## Overview

Pock is a SwiftUI-based iOS personal finance app built around a single observable store. The app uses Swift Observation for reactive state management and manual persistence (UserDefaults + Codable + iCloud) rather than Core Data.

## Architecture Pattern

**State Management**: Single Observable Store
- Central store: `TransactionStore` (singleton)
- Uses Swift Observation (`@Observable`) for reactive updates
- Environment-based dependency injection throughout the view hierarchy

**UI Framework**: SwiftUI
- Tab-based navigation (5 tabs: Home, History, Add, Insight, Settings)
- Feature-organized views in `Pock/Views/`
- Reusable components in `Pock/Views/Components/`
- Design system in `Pock/Views/Components/DesignSystem/` and `Pock/Theme/`

## Layer Structure

```
Pock/ (Main App Target)
├── Models/           # Domain models (Transaction, Account, Goal, etc.)
├── Store/            # State management
│   ├── TransactionStore.swift    # Central store
│   └── DemoData.swift            # Demo-mode seed data
├── Services/         # Business logic & external integrations
│   ├── Scan/         # Receipt scanning (on-device + API)
│   ├── CloudBackup.swift
│   ├── ProStore.swift
│   ├── NotificationManager.swift
│   ├── AppLock.swift
│   └── WidgetSync.swift
├── Views/            # SwiftUI views by feature
│   ├── Components/   # Reusable UI components
│   ├── Home/
│   ├── Budget/
│   ├── Goals/
│   └── Settings/
├── Theme/            # AppTheme, AppAppearance, AppFont
└── Intents/          # Deep linking & Siri intents

PockShared/           # Localization, shared resources
PockWidget/           # Home screen widgets
```

## Store Architecture

### TransactionStore (Central Store)

The `TransactionStore` is the main singleton that owns all domain state and provides a unified interface for the app.

**Responsibilities**:
- Transaction CRUD operations
- Recurring transaction materialization
- Trip management
- Currency, appearance, font, language settings
- Onboarding state
- Demo mode management
- Cloud backup orchestration
- Notification orchestration
- Widget synchronization
- Persistence coordination

## Data Flow

### Reading Data
```
View → Environment(TransactionStore) → Computed properties / query methods
```

### Writing Data
```
View → TransactionStore method → Persistence → Widget/Notification sync
```

### Persistence Flow
```
Mutation → save() → UserDefaults → Cloud backup schedule → Widget sync
```

## Key Design Decisions

### 1. Manual Persistence (No Core Data)
- UserDefaults for simple settings (currency, appearance, preferences)
- Codable for complex collections (transactions, goals, accounts)
- iCloud backup via JSON snapshots (`CloudBackup` service)
- **Trade-off**: Simpler stack, no migrations, but manual caching and performance tuning

### 2. On-Device Receipt Scanning
- Custom OCR pipeline in `Services/Scan/`
- Hybrid approach: on-device parsing + optional cloud API for labeling
- Merchant memory for learning from user corrections

### 3. Widget Integration
- Separate widget target with shared models
- `WidgetSync` service to keep widgets updated
- Multiple widget types (balance, budget, month summary)

## Future Improvements

### Short-term
- Extract domains from TransactionStore (trips, notifications)
- Implement proper error handling boundaries

### Medium-term
- Consider SwiftData migration for better persistence
- Introduce a proper DI container
- Add integration tests for critical flows

### Long-term
- Evaluate TCA (The Composable Architecture) for predictable state management
- Implement background sync with proper conflict resolution
- Add analytics and crash reporting

## Testing Strategy

### Unit Tests
- Test business logic without persistence

### Integration Tests
- Test store interactions
- Test persistence flows
- Test notification scheduling

### UI Tests
- Test critical user flows
- Test navigation
- Test deep linking
