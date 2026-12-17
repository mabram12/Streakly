import XCTest
@testable import StreaklyCore

final class StreakTests: XCTestCase {
    var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.firstWeekday = 2 // weeks start Monday
        return c
    }()

    // 2026-12-14 is a Monday.
    let monday = Day(year: 2026, month: 12, day: 14)

    func habit(_ schedule: HabitSchedule = .daily, target: Int = 1, created: Day, done: [Day]) -> Habit {
        var h = Habit(name: "Test", schedule: schedule, dailyTarget: target, createdAt: created)
        for d in done { h.setCount(target, on: d) }
        return h
    }

    func testDayKeyRoundTrip() throws {
        let d = Day(year: 2026, month: 3, day: 7)
        XCTAssertEqual(d.key, "2026-03-07")
        XCTAssertEqual(Day(key: "2026-03-07"), d)
        XCTAssertEqual(monday.weekday(calendar: cal), 2)
        XCTAssertEqual(Day(year: 2026, month: 12, day: 31).adding(days: 1, calendar: cal), Day(year: 2027, month: 1, day: 1))
        let data = try JSONEncoder().encode(d)
        XCTAssertEqual(String(data: data, encoding: .utf8), "\"2026-03-07\"")
        XCTAssertEqual(try JSONDecoder().decode(Day.self, from: data), d)
    }

    func testDailyStreakPendingToday() {
        let today = monday.adding(days: 6, calendar: cal) // Sunday
        let done = (1...5).map { monday.adding(days: $0, calendar: cal) } // Tue…Sat
        let h = habit(created: monday, done: done)
        let s = HabitStats(habit: h, today: today, calendar: cal)
        // Today isn't done yet, but the streak is still alive.
        XCTAssertEqual(s.currentStreak, Streak(value: 5, unit: .days))
        XCTAssertEqual(s.bestStreak.value, 5)
    }

    func testDailyStreakBrokenYesterday() {
        let today = monday.adding(days: 6, calendar: cal)
        let done = [monday, monday.adding(days: 1, calendar: cal), today]
        let h = habit(created: monday, done: done)
        let s = HabitStats(habit: h, today: today, calendar: cal)
        XCTAssertEqual(s.currentStreak.value, 1)
        XCTAssertEqual(s.bestStreak.value, 2)
    }

    func testWeekdayScheduleSkipsOffDays() {
        // Mon/Wed/Fri habit, done on every due day for two weeks.
        let schedule = HabitSchedule.weekdays([2, 4, 6])
        let done = [0, 2, 4, 7, 9, 11].map { monday.adding(days: $0, calendar: cal) }
        let today = monday.adding(days: 13, calendar: cal) // Sunday, not due
        let h = habit(schedule, created: monday, done: done)
        XCTAssertEqual(HabitStats(habit: h, today: today, calendar: cal).currentStreak.value, 6)
    }

    func testTimesPerWeekStreakInWeeks() {
        let schedule = HabitSchedule.timesPerWeek(3)
        // Week 1: 3 times, week 2: 3 times, week 3 (current): 1 so far.
        let done = [0, 2, 4, 7, 8, 9, 14].map { monday.adding(days: $0, calendar: cal) }
        let today = monday.adding(days: 15, calendar: cal)
        let h = habit(schedule, created: monday, done: done)
        let s = HabitStats(habit: h, today: today, calendar: cal)
        XCTAssertEqual(s.currentStreak, Streak(value: 2, unit: .weeks))
        XCTAssertEqual(s.currentStreak.label, "2 weeks")
    }

    func testTargetCountAndTapCycle() {
        var h = Habit(name: "Water", dailyTarget: 3, createdAt: monday)
        h.tap(on: monday)
        h.tap(on: monday)
        XCTAssertFalse(h.isComplete(on: monday))
        XCTAssertEqual(h.progress(on: monday), 2.0 / 3.0, accuracy: 0.001)
        h.tap(on: monday)
        XCTAssertTrue(h.isComplete(on: monday))
        h.tap(on: monday) // tapping a finished day resets it
        XCTAssertEqual(h.count(on: monday), 0)
        XCTAssertNil(h.log[monday.key])
    }

    func testCompletionRate() {
        let today = monday.adding(days: 9, calendar: cal)
        let done = [0, 1, 2, 3, 4].map { monday.adding(days: $0, calendar: cal) }
        let h = habit(created: monday, done: done)
        // 9 finished days (today pending is ignored), 5 done.
        XCTAssertEqual(HabitStats(habit: h, today: today, calendar: cal).completionRate(lastDays: 30), 5.0 / 9.0, accuracy: 0.001)
    }

    func testBackfilledLogExtendsHistory() {
        let earlier = monday.adding(days: -2, calendar: cal)
        let h = habit(created: monday, done: [earlier, earlier.adding(days: 1, calendar: cal), monday])
        XCTAssertEqual(h.firstDay, earlier)
        XCTAssertEqual(HabitStats(habit: h, today: monday, calendar: cal).currentStreak.value, 3)
    }

    func testScheduleCodableRoundTrip() throws {
        for s in [HabitSchedule.daily, .weekdays([1, 7]), .timesPerWeek(4)] {
            let data = try JSONEncoder().encode(s)
            XCTAssertEqual(try JSONDecoder().decode(HabitSchedule.self, from: data), s)
        }
        XCTAssertEqual(HabitSchedule.weekdays([2, 3, 4, 5, 6]).summary, "Weekdays")
        XCTAssertEqual(HabitSchedule.timesPerWeek(3).summary, "3× a week")
    }
}

final class PremiumTests: XCTestCase {
    func testFreeTierLimit() {
        XCTAssertTrue(FreeTier.canAddHabit(activeCount: 2, isPremium: false))
        XCTAssertFalse(FreeTier.canAddHabit(activeCount: 3, isPremium: false))
        XCTAssertTrue(FreeTier.canAddHabit(activeCount: 50, isPremium: true))
    }

    func testCSVEscaping() {
        let d = Day(year: 2026, month: 1, day: 2)
        var h = Habit(name: "Read, \"slowly\"", dailyTarget: 2, createdAt: d)
        h.setCount(2, on: d)
        let csv = CSVExporter.export([h])
        XCTAssertEqual(csv, "date,habit,count,target,completed\n2026-01-02,\"Read, \"\"slowly\"\"\",2,2,true\n")
    }

    func testWidgetSnapshot() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let d = Day(year: 2026, month: 12, day: 14)
        var a = Habit(name: "A", createdAt: d)
        a.setCount(1, on: d)
        let b = Habit(name: "B", createdAt: d)
        let archived = Habit(name: "C", createdAt: d, archived: true)
        let snap = WidgetSnapshot.make(habits: [a, b, archived], today: d, calendar: cal)
        XCTAssertEqual(snap.items.count, 2)
        XCTAssertEqual(snap.completion, 0.5, accuracy: 0.001)
        XCTAssertEqual(snap.items.first?.streak, 1)
    }
}
