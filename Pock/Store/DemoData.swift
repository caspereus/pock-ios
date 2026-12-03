//
//  DemoData.swift
//  Pock
//

import Foundation

enum PockDemoData {
    struct Snapshot {
        var transactions: [Transaction]
        var recurrings: [RecurringTransaction]
        var goals: [FinancialGoal]
        var trips: [Trip]
        var tripModeEnabled: Bool
        var currentTripID: UUID?
        var assets: [NetWorthAsset]
        var accounts: [Account]
        var budgetLimits: [SpendCategory: CategoryBudget]
    }

    static let legacyTransactionTitles: Set<String> = [
        "Belanja bulanan",
        "Gaji bulanan",
        "Kopi",
        "Grab",
        "Netflix",
        "Token listrik",
        "Apotek",
    ]
    static let legacyRecurringTitles: Set<String> = [
        "Netflix",
        "Gaji bulanan",
    ]
    static let legacyGoalNames: Set<String> = [
        "Dana darurat",
        "Liburan",
    ]
    static let legacyAssetNames: Set<String> = [
        "Tabungan",
        "BBCA",
        "Emas",
        "Kredit motor",
    ]
    static let legacyBudgetCategories: Set<SpendCategory> = [
        .food,
        .transport,
        .shopping,
        .bills,
        .entertainment,
        .health,
    ]

    static func needsRefresh(generatedAt: Date?, now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard let generatedAt else { return true }
        return !calendar.isDate(generatedAt, equalTo: now, toGranularity: .month)
    }

    static func make(now: Date = .now, calendar: Calendar = .current) -> Snapshot {
        let baliID = UUID()
        let prauID = UUID()
        let salaryID = UUID()
        let rentID = UUID()
        let indihomeID = UUID()
        let bpjsID = UUID()
        let netflixID = UUID()
        let spotifyID = UUID()

        let baliStart = offset(38, hour: 8, now: now, calendar: calendar)
        let baliEnd = offset(42, hour: 18, now: now, calendar: calendar)
        let prauStart = offset(-44, hour: 5, now: now, calendar: calendar)
        let prauEnd = offset(-42, hour: 20, now: now, calendar: calendar)
        let prauDays = Set((42...44).map { calendar.startOfDay(for: offset(-$0, hour: 12, now: now, calendar: calendar)) })

        // Anchor monthly income to payday, including short months and day-one installs.
        let salaryStart = dateInMonth(offset: -2, day: 1, hour: 9, from: now, calendar: calendar) ?? now
        let rentStart = dateInMonth(offset: -2, day: 1, hour: 8, from: now, calendar: calendar)
            ?? offset(-62, hour: 8, now: now, calendar: calendar)
        let indihomeStart = dateInMonth(offset: -2, day: 6, hour: 9, from: now, calendar: calendar)
            ?? offset(-57, hour: 9, now: now, calendar: calendar)
        let bpjsStart = dateInMonth(offset: -2, day: 8, hour: 10, from: now, calendar: calendar)
            ?? offset(-55, hour: 10, now: now, calendar: calendar)
        let netflixStart = dateInMonth(offset: -2, day: 4, hour: 7, from: now, calendar: calendar)
            ?? offset(-59, hour: 7, now: now, calendar: calendar)
        let spotifyStart = dateInMonth(offset: -2, day: 11, hour: 7, from: now, calendar: calendar)
            ?? offset(-52, hour: 7, now: now, calendar: calendar)

        var salary = RecurringTransaction(
            id: salaryID,
            title: "Gaji bulanan",
            amount: 12_500_000,
            type: .income,
            category: .salary,
            note: "Take-home BCA, setelah PPh & BPJS",
            frequency: .monthly,
            startDate: salaryStart
        )
        var rent = RecurringTransaction(
            id: rentID,
            title: "Sewa kos",
            amount: 2_500_000,
            type: .expense,
            category: .bills,
            note: "Kos furnished Tebet, Jakarta Selatan",
            frequency: .monthly,
            startDate: rentStart
        )
        var indihome = RecurringTransaction(
            id: indihomeID,
            title: "WiFi IndiHome",
            amount: 355_000,
            type: .expense,
            category: .bills,
            note: "IndiHome 50 Mbps, bayar via MyIndiHome",
            frequency: .monthly,
            startDate: indihomeStart
        )
        var bpjs = RecurringTransaction(
            id: bpjsID,
            title: "BPJS Kesehatan",
            amount: 150_000,
            type: .expense,
            category: .health,
            note: "Kelas 1, bayar mandiri via Mobile JKN",
            frequency: .monthly,
            startDate: bpjsStart
        )
        var netflix = RecurringTransaction(
            id: netflixID,
            title: "Netflix",
            amount: 54_000,
            type: .expense,
            category: .entertainment,
            note: "Mobile, bayar kartu BCA",
            frequency: .monthly,
            startDate: netflixStart
        )
        var spotify = RecurringTransaction(
            id: spotifyID,
            title: "Spotify",
            amount: 54_990,
            type: .expense,
            category: .entertainment,
            note: "Individual",
            frequency: .monthly,
            startDate: spotifyStart
        )

        var transactions: [Transaction] = []
        func post(_ recurring: inout RecurringTransaction) {
            let result = materialized(recurring, through: now, calendar: calendar)
            transactions.append(contentsOf: result.posted)
            recurring.lastPostedDate = result.lastPosted
        }
        post(&salary)
        post(&rent)
        post(&indihome)
        post(&bpjs)
        post(&netflix)
        post(&spotify)

        transactions.append(contentsOf: monthlyUtilities(now: now, calendar: calendar, skipping: prauDays))
        transactions.append(contentsOf: groceries(now: now, calendar: calendar, skipping: prauDays))
        transactions.append(contentsOf: dailyLife(now: now, calendar: calendar, skipping: prauDays))
        transactions.append(contentsOf: oneOffs(now: now, calendar: calendar))
        transactions.append(contentsOf: prauTrip(id: prauID, now: now, calendar: calendar))
        transactions.append(contentsOf: baliPrep(id: baliID, now: now, calendar: calendar))

        let goals = [
            FinancialGoal(
                name: "Dana darurat",
                targetAmount: 25_000_000,
                kind: .emergency,
                deadline: calendar.date(byAdding: .month, value: 8, to: now),
                createdAt: calendar.date(byAdding: .month, value: -6, to: now) ?? now,
                contributions: [
                    GoalContribution(amount: 2_500_000, date: offset(-70, hour: 10, now: now, calendar: calendar), note: "Transfer ke tabungan BCA"),
                    GoalContribution(amount: 2_000_000, date: offset(-42, hour: 10, now: now, calendar: calendar), note: "Sisa gaji"),
                    GoalContribution(amount: 2_200_000, date: offset(-18, hour: 10, now: now, calendar: calendar), note: "Sisa gaji"),
                    GoalContribution(amount: 1_800_000, date: offset(-4, hour: 10, now: now, calendar: calendar), note: "Sisa gaji"),
                ]
            ),
            FinancialGoal(
                name: "Liburan Bali",
                targetAmount: 8_000_000,
                kind: .vacation,
                deadline: baliStart,
                createdAt: calendar.date(byAdding: .month, value: -4, to: now) ?? now,
                contributions: [
                    GoalContribution(amount: 1_500_000, date: offset(-75, hour: 11, now: now, calendar: calendar), note: "Nabung Canggu"),
                    GoalContribution(amount: 1_500_000, date: offset(-48, hour: 11, now: now, calendar: calendar), note: "Auto debit BCA"),
                    GoalContribution(amount: 2_000_000, date: offset(-16, hour: 11, now: now, calendar: calendar), note: "Tiket & villa sudah dibayar"),
                ]
            ),
        ]

        let bcaAccountID = UUID()
        let gopayAccountID = UUID()
        let tabunganAccountID = UUID()
        let tunaiAccountID = UUID()
        let danaAccountID = UUID()

        let accounts = [
            Account(
                id: bcaAccountID,
                name: "BCA",
                type: .bank,
                currencyCode: "IDR",
                balance: 8_750_000,
                isMain: true,
                includeInNetWorth: true,
                note: "Rekening gaji, cabang Sudirman",
                createdAt: calendar.date(byAdding: .month, value: -18, to: now) ?? now
            ),
            Account(
                id: gopayAccountID,
                name: "GoPay",
                type: .ewallet,
                currencyCode: "IDR",
                balance: 485_000,
                includeInNetWorth: true,
                note: "QRIS harian & GoFood",
                createdAt: calendar.date(byAdding: .month, value: -14, to: now) ?? now
            ),
            Account(
                id: tabunganAccountID,
                name: "Tabungan BCA",
                type: .bank,
                currencyCode: "IDR",
                balance: 14_200_000,
                includeInNetWorth: true,
                note: "Dana darurat + sisa gaji",
                createdAt: calendar.date(byAdding: .month, value: -12, to: now) ?? now
            ),
            Account(
                id: tunaiAccountID,
                name: "Tunai",
                type: .cash,
                currencyCode: "IDR",
                balance: 350_000,
                includeInNetWorth: true,
                note: "Dompet & parkir",
                createdAt: calendar.date(byAdding: .month, value: -10, to: now) ?? now
            ),
            Account(
                id: danaAccountID,
                name: "DANA",
                type: .ewallet,
                currencyCode: "IDR",
                balance: 220_000,
                includeInNetWorth: true,
                note: "Top-up e-money & tagihan",
                createdAt: calendar.date(byAdding: .month, value: -8, to: now) ?? now
            ),
        ]

        // Keep non-cash holdings — account balances cover liquid cash instead.
        let assets = [
            NetWorthAsset(
                name: "Reksa Dana Bibit",
                kind: .other,
                quantity: 1,
                pricePerUnit: 4_850_000,
                note: "Pasar uang, auto-invest tiap gajian",
                createdAt: calendar.date(byAdding: .month, value: -10, to: now) ?? now,
                updatedAt: offset(-5, hour: 11, now: now, calendar: calendar)
            ),
            NetWorthAsset(
                name: "Emas Antam 2gr",
                kind: .gold,
                quantity: 2,
                pricePerUnit: 1_520_000,
                note: "Beli di Pegadaian Tebet",
                createdAt: calendar.date(byAdding: .month, value: -8, to: now) ?? now,
                updatedAt: offset(-12, hour: 11, now: now, calendar: calendar)
            ),
            NetWorthAsset(
                name: "BBCA",
                kind: .stock,
                quantity: 100,
                pricePerUnit: 9_450,
                note: "1 lot, beli di Stockbit",
                createdAt: calendar.date(byAdding: .month, value: -5, to: now) ?? now,
                updatedAt: offset(-1, hour: 16, now: now, calendar: calendar)
            ),
            NetWorthAsset(
                name: "Yamaha NMAX 2022",
                kind: .vehicle,
                quantity: 1,
                pricePerUnit: 18_500_000,
                note: "Bekas, sudah lunas, parkir kos",
                createdAt: calendar.date(byAdding: .month, value: -16, to: now) ?? now,
                updatedAt: offset(-20, hour: 11, now: now, calendar: calendar)
            ),
            NetWorthAsset(
                name: "SPayLater",
                kind: .debt,
                quantity: 1,
                pricePerUnit: 980_000,
                note: "Sisa tenor 3 bulan",
                createdAt: calendar.date(byAdding: .month, value: -2, to: now) ?? now,
                updatedAt: offset(-8, hour: 12, now: now, calendar: calendar)
            ),
        ]

        var demoTransactions = transactions.sorted { $0.date > $1.date }
        // Tag a few recent rows so Home metadata shows account names.
        for index in demoTransactions.indices {
            switch demoTransactions[index].title {
            case "Fore Coffee", "Kopi Kenangan", "Tomoro Coffee", "GoFood", "GrabFood":
                demoTransactions[index].accountID = gopayAccountID
            case "Tokopedia", "Shopee", "Uniqlo", "Sociolla":
                demoTransactions[index].accountID = bcaAccountID
            case "Gaji bulanan":
                demoTransactions[index].accountID = bcaAccountID
            case "Token listrik PLN", "PDAM", "Paket Telkomsel", "Pulsa Telkomsel":
                demoTransactions[index].accountID = danaAccountID
            case "Parkir mall", "Iuran RT":
                demoTransactions[index].accountID = tunaiAccountID
            default:
                break
            }
        }

        return Snapshot(
            transactions: demoTransactions,
            recurrings: [salary, rent, indihome, bpjs, netflix, spotify],
            goals: goals,
            trips: [
                Trip(
                    id: baliID,
                    name: "Bali",
                    startDate: baliStart,
                    endDate: baliEnd,
                    createdAt: offset(-28, hour: 13, now: now, calendar: calendar),
                    note: "Canggu 4 malam, terbang dari CGK"
                ),
                Trip(
                    id: prauID,
                    name: "Gunung Prau",
                    startDate: prauStart,
                    endDate: prauEnd,
                    createdAt: offset(-50, hour: 20, now: now, calendar: calendar),
                    note: "Weekend trip dari Jakarta via Wonosobo"
                ),
            ],
            tripModeEnabled: true,
            currentTripID: baliID,
            assets: assets,
            accounts: accounts,
            // Sized for the seed lifestyle (kos + daily spend + Bali prep in-month).
            // Home only sums monthly envelopes — keep overall remaining positive through month-end.
            budgetLimits: [
                .food: CategoryBudget(amount: 3_000_000, period: .monthly),
                .coffee: CategoryBudget(amount: 200_000, period: .weekly),
                .transport: CategoryBudget(amount: 2_800_000, period: .monthly),
                .shopping: CategoryBudget(amount: 1_200_000, period: .monthly),
                .bills: CategoryBudget(amount: 6_000_000, period: .monthly),
                .entertainment: CategoryBudget(amount: 200_000, period: .weekly),
                .health: CategoryBudget(amount: 400_000, period: .monthly),
            ]
        )
    }

    // MARK: - Recurring posts

    private static func materialized(
        _ recurring: RecurringTransaction,
        through now: Date,
        calendar: Calendar
    ) -> (posted: [Transaction], lastPosted: Date?) {
        var posted: [Transaction] = []
        var lastPosted: Date?
        let limit = calendar.startOfDay(for: now)
        let hour = calendar.component(.hour, from: recurring.startDate)
        let minute = calendar.component(.minute, from: recurring.startDate)

        for offsetIndex in 0..<36 {
            guard let day = recurring.occurrenceDate(offset: offsetIndex, calendar: calendar) else { break }
            if day > limit { break }
            lastPosted = day
            let timed = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
            let date = min(timed, now)
            posted.append(
                Transaction(
                    title: recurring.title,
                    amount: recurring.amount,
                    type: recurring.type,
                    category: recurring.category,
                    date: date,
                    note: recurring.note,
                    recurringID: recurring.id
                )
            )
        }
        return (posted, lastPosted)
    }

    // MARK: - Monthly Indonesian bills & groceries

    private static func monthlyUtilities(
        now: Date,
        calendar: Calendar,
        skipping: Set<Date>
    ) -> [Transaction] {
        var items: [Transaction] = []
        for monthsAgo in 0...2 {
            if let date = monthDate(monthsAgo: monthsAgo, day: 14, hour: 10, now: now, calendar: calendar) {
                items.append(Transaction(title: "Token listrik PLN", amount: 200_000, type: .expense, category: .bills, date: date, note: "Token 40 kWh, kos Tebet"))
            }
            if let date = monthDate(monthsAgo: monthsAgo, day: 16, hour: 9, now: now, calendar: calendar) {
                items.append(Transaction(title: "PDAM", amount: 85_000, type: .expense, category: .bills, date: date, note: "Air kos, bayar via DANA"))
            }
            if let date = monthDate(monthsAgo: monthsAgo, day: 3, hour: 8, now: now, calendar: calendar) {
                items.append(Transaction(title: "Paket Telkomsel", amount: 150_000, type: .expense, category: .bills, date: date, note: "Combo Sakti 55GB"))
            }
            if let date = monthDate(monthsAgo: monthsAgo, day: 21, hour: 11, now: now, calendar: calendar) {
                items.append(
                    Transaction(
                        title: "Cicilan SPayLater",
                        amount: 350_000,
                        type: .expense,
                        category: .shopping,
                        date: date,
                        note: "Tenor Shopee"
                    )
                )
            }
            if let date = monthDate(monthsAgo: monthsAgo, day: 9, hour: 9, now: now, calendar: calendar) {
                items.append(Transaction(title: "Iuran RT", amount: 75_000, type: .expense, category: .bills, date: date, note: "Kas RT Tebet Barat"))
            }
        }
        return items.filter { !skipping.contains(calendar.startOfDay(for: $0.date)) && $0.date <= now }
    }

    private static func groceries(
        now: Date,
        calendar: Calendar,
        skipping: Set<Date>
    ) -> [Transaction] {
        let monthly: [(Int, Int, String, Double, String)] = [
            (2, 10, "Beli beras 5kg", 82_000, "Beras Ramos, Indomaret Tebet"),
            (3, 11, "Telur 1kg", 32_000, "Pasar Tebet Timur"),
            (7, 9, "Tempe & tahu", 20_000, "Warung depan kos"),
            (9, 18, "Minyak goreng 2L", 42_000, "Filma, Alfamart Menteng Dalam"),
            (12, 16, "Belanja Superindo", 285_000, "Superindo Tebet — bumbu, susu, mie"),
            (16, 11, "Daging ayam 1kg", 48_000, "Pasar Santa"),
            (18, 8, "Sayur pasar", 55_000, "Kangkung, wortel, bawang — Pasar Tebet"),
            (22, 20, "Indomaret", 67_000, "Snack, galon Aqua, tissue"),
            (26, 10, "Gula & kopi sachet", 38_000, "Gula 1kg + Kapal Api, Alfamidi"),
        ]

        var items: [Transaction] = []
        for monthsAgo in 0...2 {
            for entry in monthly {
                guard let date = monthDate(
                    monthsAgo: monthsAgo,
                    day: entry.0,
                    hour: entry.1,
                    now: now,
                    calendar: calendar
                ) else { continue }
                items.append(
                    Transaction(
                        title: entry.2,
                        amount: entry.3,
                        type: .expense,
                        category: .food,
                        date: date,
                        note: entry.4
                    )
                )
            }
        }
        return items.filter { !skipping.contains(calendar.startOfDay(for: $0.date)) && $0.date <= now }
    }

    // MARK: - Daily life

    private static func dailyLife(
        now: Date,
        calendar: Calendar,
        skipping: Set<Date>
    ) -> [Transaction] {
        guard let start = calendar.date(byAdding: .day, value: -89, to: calendar.startOfDay(for: now)) else {
            return []
        }

        var items: [Transaction] = []
        var day = start
        let today = calendar.startOfDay(for: now)

        while day <= today {
            defer { day = calendar.date(byAdding: .day, value: 1, to: day) ?? today.addingTimeInterval(86_400) }
            if skipping.contains(day) { continue }

            let daysAgo = calendar.dateComponents([.day], from: day, to: today).day ?? 0
            let weekday = calendar.component(.weekday, from: day)

            if let coffee = coffee(on: day, daysAgo: daysAgo, weekday: weekday, calendar: calendar) {
                items.append(coffee)
            }
            if let lunch = lunch(on: day, daysAgo: daysAgo, weekday: weekday, calendar: calendar) {
                items.append(lunch)
            }
            if let dinner = dinner(on: day, daysAgo: daysAgo, weekday: weekday, calendar: calendar) {
                items.append(dinner)
            }
            if let ride = ride(on: day, daysAgo: daysAgo, weekday: weekday, calendar: calendar) {
                items.append(ride)
            }
            if daysAgo % 12 == 3, weekday != 1 {
                items.append(
                    Transaction(
                        title: "Pertalite",
                        amount: 25_000,
                        type: .expense,
                        category: .transport,
                        date: at(day, hour: 17, minute: 40, calendar: calendar),
                        note: "Isi 2 liter, SPBU Pertamina Tebet"
                    )
                )
            }
        }

        // Today's sample activity is available even before its usual clock time.
        // Keep posted rows at or before now so a midnight install has spending.
        return items.map { item in
            var transaction = item
            transaction.date = min(transaction.date, now)
            return transaction
        }
    }

    private static func coffee(on day: Date, daysAgo: Int, weekday: Int, calendar: Calendar) -> Transaction? {
        let kenangan: [(String, Double, String)] = [
            ("Kopi Kenangan", 24_000, "Kopi susu gula aren — Sudirman"),
            ("Kopi Kenangan", 22_000, "Americano — Tebet"),
            ("Kopi Kenangan", 28_000, "Cold brew — Kuningan"),
        ]
        let fore: [(String, Double, String)] = [
            ("Fore Coffee", 26_000, "Americano — Menara Astra"),
            ("Fore Coffee", 34_000, "Butterscotch sea salt latte — SCBD"),
        ]
        let tomoro: [(String, Double, String)] = [
            ("Tomoro Coffee", 22_000, "Aren latte — MRT Bendungan Hilir"),
            ("Tomoro Coffee", 25_000, "Americano — Karet"),
        ]
        let starbucks: [(String, Double, String)] = [
            ("Starbucks", 65_000, "Caffe Latte Grande — Pacific Place"),
            ("Starbucks", 58_000, "Iced Americano — Grand Indonesia"),
        ]

        let pick: (String, Double, String, Int)
        switch weekday {
        case 1:
            guard daysAgo % 21 == 0 else { return nil }
            let item = tomoro[daysAgo % tomoro.count]
            pick = (item.0, item.1, item.2, 10)
        case 7:
            if daysAgo % 14 == 2 {
                let item = starbucks[daysAgo % starbucks.count]
                pick = (item.0, item.1, item.2, 11)
            } else if daysAgo % 2 == 0 {
                let item = tomoro[daysAgo % tomoro.count]
                pick = (item.0, item.1, item.2, 10)
            } else {
                return nil
            }
        case 4:
            guard daysAgo % 2 == 1 else { return nil }
            let item = fore[daysAgo % fore.count]
            pick = (item.0, item.1, item.2, 8)
        default:
            if daysAgo % 3 == 0 {
                let item = fore[daysAgo % fore.count]
                pick = (item.0, item.1, item.2, 8)
            } else {
                let item = kenangan[daysAgo % kenangan.count]
                pick = (item.0, item.1, item.2, 8)
            }
        }

        return Transaction(
            title: pick.0,
            amount: pick.1,
            type: .expense,
            category: .coffee,
            date: at(day, hour: pick.3, minute: 5 + (daysAgo % 25), calendar: calendar),
            note: pick.2
        )
    }

    private static func lunch(on day: Date, daysAgo: Int, weekday: Int, calendar: Calendar) -> Transaction? {
        guard (2...6).contains(weekday) else { return nil }
        guard daysAgo % 7 != 3 else { return nil }

        let meals: [(String, Double, String)] = [
            ("Warteg", 22_000, "Nasi, ayam, sayur — dekat kantor Sudirman"),
            ("Nasi Padang", 38_000, "Rendang + telur — Sederhana Kuningan"),
            ("Ayam geprek", 28_000, "Level 3 — foodcourt Plaza Indonesia"),
            ("Bakmi GM", 45_000, "Bakmi special + pangsit — Thamrin"),
            ("HokBen", 42_000, "Paket B — MRT Dukuh Atas"),
            ("Gado-gado", 25_000, "Gado-gado Bon Bin — Menteng"),
            ("GoFood", 58_000, "McD via GoFood — lunch hujan"),
            ("Sate", 48_000, "Sate Ayam Senayan — 10 tusuk"),
        ]
        let meal = meals[daysAgo % meals.count]
        return Transaction(
            title: meal.0,
            amount: meal.1,
            type: .expense,
            category: .food,
            date: at(day, hour: 12, minute: 10 + (daysAgo % 35), calendar: calendar),
            note: meal.2
        )
    }

    private static func dinner(on day: Date, daysAgo: Int, weekday: Int, calendar: Calendar) -> Transaction? {
        switch weekday {
        case 3, 5, 7:
            break
        default:
            return nil
        }

        let meals: [(String, Double, String)] = [
            ("GrabFood", 72_000, "Seblak Jeletet + es teh — Tebet"),
            ("GoFood", 55_000, "Ayam geprek Bensu + es jeruk"),
            ("Mie Gacoan", 48_000, "Mie devil level 2 — Tebet"),
            ("Chatime", 32_000, "Brown sugar pearl milk tea — Senayan City"),
            ("Mixue", 16_000, "Ice cream boba — dekat kos"),
            ("Nasi Padang", 42_000, "Makan malam — warung Tebet"),
        ]
        let meal = meals[daysAgo % meals.count]
        return Transaction(
            title: meal.0,
            amount: meal.1,
            type: .expense,
            category: .food,
            date: at(day, hour: 19, minute: 5 + (daysAgo % 40), calendar: calendar),
            note: meal.2
        )
    }

    private static func ride(on day: Date, daysAgo: Int, weekday: Int, calendar: Calendar) -> Transaction? {
        switch weekday {
        case 2, 4, 6:
            let titles: [(String, Double, String)] = [
                ("Grab", 32_000, "GrabBike Tebet → Sudirman"),
                ("Gojek", 28_000, "GoRide pulang ke kos"),
                ("MRT", 14_000, "MRT Blok M → Bundaran HI"),
                ("TransJakarta", 3_500, "TJ koridor 6 — Ragunan–Dukuh Atas"),
            ]
            let item = titles[daysAgo % titles.count]
            return Transaction(
                title: item.0,
                amount: item.1,
                type: .expense,
                category: .transport,
                date: at(day, hour: weekday == 6 ? 18 : 7, minute: 20 + (daysAgo % 15), calendar: calendar),
                note: item.2
            )
        case 7 where daysAgo % 2 == 0:
            return Transaction(
                title: "Grab",
                amount: 65_000,
                type: .expense,
                category: .transport,
                date: at(day, hour: 20, minute: 15, calendar: calendar),
                note: "GrabCar ke Senayan City"
            )
        default:
            return nil
        }
    }

    // MARK: - One-offs, trips, upcoming bills

    private static func oneOffs(now: Date, calendar: Calendar) -> [Transaction] {
        [
            Transaction(title: "Freelance UI", amount: 2_500_000, type: .income, category: .freelance, date: offset(-19, hour: 15, now: now, calendar: calendar), note: "Landing page klien Jakarta Selatan"),
            Transaction(title: "Uang dari mama", amount: 500_000, type: .income, category: .gift, date: offset(-27, hour: 16, now: now, calendar: calendar), note: "Transfer DANA"),
            Transaction(title: "Uniqlo", amount: 299_000, type: .expense, category: .shopping, date: offset(-6, hour: 16, now: now, calendar: calendar), note: "Kaos Airism — Grand Indonesia"),
            Transaction(title: "Shopee", amount: 187_000, type: .expense, category: .shopping, date: offset(-11, hour: 21, now: now, calendar: calendar), note: "Toples + charger Type-C"),
            Transaction(title: "Tokopedia", amount: 125_000, type: .expense, category: .shopping, date: offset(-33, hour: 20, now: now, calendar: calendar), note: "Sarung motor + helm cover"),
            Transaction(title: "Sociolla", amount: 158_000, type: .expense, category: .shopping, date: offset(-24, hour: 19, now: now, calendar: calendar), note: "Sunscreen — Senayan City"),
            Transaction(title: "Miniso", amount: 72_000, type: .expense, category: .shopping, date: offset(-15, hour: 17, now: now, calendar: calendar), note: "Toiletries — Plaza Indonesia"),
            Transaction(title: "XXI", amount: 55_000, type: .expense, category: .entertainment, date: offset(-9, hour: 20, now: now, calendar: calendar), note: "Film malam, m-tix — Plaza Indonesia"),
            Transaction(title: "CGV", amount: 50_000, type: .expense, category: .entertainment, date: offset(-37, hour: 19, now: now, calendar: calendar), note: "Nonton weekend — Grand Indonesia"),
            Transaction(title: "Apotek K-24", amount: 52_000, type: .expense, category: .health, date: offset(-13, hour: 16, now: now, calendar: calendar), note: "Paracetamol & vitamin C — Tebet"),
            Transaction(title: "Kimia Farma", amount: 95_000, type: .expense, category: .health, date: offset(-31, hour: 11, now: now, calendar: calendar), note: "Obat batuk — Menteng"),
            Transaction(title: "Pulsa Telkomsel", amount: 50_000, type: .expense, category: .bills, date: offset(-17, hour: 8, now: now, calendar: calendar), note: "Isi pulsa via DANA"),
            Transaction(title: "Parkir mall", amount: 10_000, type: .expense, category: .transport, date: offset(-6, hour: 18, now: now, calendar: calendar), note: "Grand Indonesia, 2 jam"),
            Transaction(title: "Top-up e-money", amount: 100_000, type: .expense, category: .transport, date: offset(-8, hour: 9, now: now, calendar: calendar), note: "Flazz BCA untuk MRT & TJ"),
            Transaction(title: "Warung kopi Tebet", amount: 35_000, type: .expense, category: .coffee, date: offset(-3, hour: 16, now: now, calendar: calendar), note: "WFC sore — QRIS GoPay"),
        ]
    }

    private static func prauTrip(id: UUID, now: Date, calendar: Calendar) -> [Transaction] {
        [
            Transaction(title: "Travel Jakarta–Wonosobo", amount: 300_000, type: .expense, category: .transport, date: offset(-44, hour: 6, now: now, calendar: calendar), note: "Shuttle PP dari Terminal Kampung Rambutan", tripID: id),
            Transaction(title: "Homestay Dieng", amount: 200_000, type: .expense, category: .bills, date: offset(-44, hour: 15, now: now, calendar: calendar), note: "1 malam dekat basecamp", tripID: id),
            Transaction(title: "Makan warung Dieng", amount: 45_000, type: .expense, category: .food, date: offset(-44, hour: 18, now: now, calendar: calendar), note: "Nasi + sayur", tripID: id),
            Transaction(title: "Kopi Dieng", amount: 25_000, type: .expense, category: .coffee, date: offset(-43, hour: 5, now: now, calendar: calendar), note: "Kopi nangka sebelum sunrise", tripID: id),
            Transaction(title: "Jeep sunrise Prau", amount: 175_000, type: .expense, category: .transport, date: offset(-43, hour: 5, minute: 20, now: now, calendar: calendar), note: "Jeep + sharing guide", tripID: id),
            Transaction(title: "Tiket Gunung Prau", amount: 30_000, type: .expense, category: .entertainment, date: offset(-43, hour: 6, now: now, calendar: calendar), note: "Tiket masuk wisatawan", tripID: id),
            Transaction(title: "Makan siang Dieng", amount: 42_000, type: .expense, category: .food, date: offset(-43, hour: 13, now: now, calendar: calendar), note: "Mie ongklok", tripID: id),
            Transaction(title: "Oleh-oleh Dieng", amount: 95_000, type: .expense, category: .shopping, date: offset(-42, hour: 11, now: now, calendar: calendar), note: "Kentang & carica", tripID: id),
            Transaction(title: "Makan Wonosobo", amount: 38_000, type: .expense, category: .food, date: offset(-42, hour: 12, now: now, calendar: calendar), note: "Sebelum pulang ke Jakarta", tripID: id),
        ]
    }

    private static func baliPrep(id: UUID, now: Date, calendar: Calendar) -> [Transaction] {
        [
            Transaction(title: "Tiket AirAsia", amount: 1_450_000, type: .expense, category: .transport, date: offset(-21, hour: 14, now: now, calendar: calendar), note: "PP CGK–DPS, booking Traveloka", tripID: id),
            Transaction(title: "Villa Canggu", amount: 1_800_000, type: .expense, category: .bills, date: offset(-18, hour: 16, now: now, calendar: calendar), note: "DP 3 malam via Airbnb", tripID: id),
            Transaction(title: "Asuransi perjalanan", amount: 85_000, type: .expense, category: .health, date: offset(-14, hour: 9, now: now, calendar: calendar), note: "Tiket.com", tripID: id),
        ]
    }

    // MARK: - Dates

    private static func offset(
        _ days: Int,
        hour: Int,
        minute: Int = 0,
        now: Date,
        calendar: Calendar
    ) -> Date {
        let day = calendar.date(byAdding: .day, value: days, to: now) ?? now
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    private static func at(_ day: Date, hour: Int, minute: Int, calendar: Calendar) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    private static func monthDate(
        monthsAgo: Int,
        day: Int,
        hour: Int,
        now: Date,
        calendar: Calendar
    ) -> Date? {
        guard let date = dateInMonth(offset: -monthsAgo, day: day, hour: hour, from: now, calendar: calendar) else {
            return nil
        }
        return date <= now ? date : nil
    }

    private static func dateInMonth(
        offset: Int,
        day: Int,
        hour: Int,
        from now: Date,
        calendar: Calendar
    ) -> Date? {
        guard let month = calendar.date(byAdding: .month, value: offset, to: now) else { return nil }
        let daysInMonth = calendar.range(of: .day, in: .month, for: month)?.count ?? day
        var components = calendar.dateComponents([.year, .month], from: month)
        components.day = min(day, daysInMonth)
        components.hour = hour
        components.minute = 0
        components.second = 0
        return calendar.date(from: components)
    }
}
