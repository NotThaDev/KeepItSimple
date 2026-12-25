# Excel reports

A user can generate an `.xlsx` report of the last complete month, quarter, or year, compared with the period before it. The maths is pure (`ReportCalculator`, no database) and the file is rendered by `ReportWorkbook` (EPPlus). Both are tested without a database.

## Periods

`ReportPeriodRange.Resolve(period, utcNow)` picks the previous complete calendar period and the one before it. End dates are exclusive.

| Period | Report covers | Compared with |
|--------|---------------|---------------|
| LastMonth | previous calendar month | the month before |
| LastQuarter | previous calendar quarter | the quarter before |
| LastYear | previous calendar year | the year before |

## Metrics

Rules are the same as Analytics (`Analytics.IsIncome` / `IsExpense`):

- **Expense**: amount below 0, category not Savings, Investments, Transfer, or Withdraw.
- **Income**: amount above 0, an income category (a custom category of kind Income counts too), not Transfer or Withdraw. Category rows and the transaction list show the category name, custom categories included.
- **Net**: income minus expenses.
- **Savings rate**: net / income, 0 when there is no income.
- **Saved** and **Invested**: money moved in the Savings and Investments categories. A move can be tagged on the sending side (negative), the receiving side (positive) or both, so each figure is the larger of the inflows and the outflows in that category; a move tagged on both sides counts once.
- **Transfers** (trend table on Summary and each Pocket sheet): net of every move that is neither income nor expense (Transfer, Withdraw, Savings, Investments, other), so each row reconciles: previous closing balance + income − expenses + transfers = closing balance. The cell comment lists the moves. Transactions have no link to the other side of a transfer, so a move is paired with the closest move of the opposite amount in another pocket within 3 days and shown as "to/from <pocket>"; unmatched moves show their category and description. On Summary a transfer between two of your pockets is listed once, from the sending side.
- **Average daily expense**: expenses / days in the period.
- **Balances**: closing = sum of current pocket balances minus every transaction dated on or after the period end; opening = closing minus every transaction in the period (all categories, transfers included). Because the starting point is the stored pocket balance, manual balance adjustments are part of the figures.
- **Categories**: share of total, count, average, previous-period amount, and delta. A category present only in the previous period shows with amount 0.
- **Top descriptions**: expenses grouped by trimmed, case-insensitive description, top 10.

The trend has one bucket per day for a month and one per month for a quarter or year.

## Sheets

Summary (KPIs with change vs previous, three charts), Trend, Expenses by category, Income by category, Top spending, one `Pocket - <name>` sheet per pocket, and Transactions (Excel table with totals row). Sheet names are cleaned of `[]:*?/\`, cut to 31 characters, and made unique. Charts read from cells on the same sheet. Empty periods show "No transactions in this period." instead of charts.

## Schedules

- One schedule per period (`LastMonth`, `LastQuarter`, `LastYear`) per user: `GET`, `PUT` (upsert, 400 on an unknown period or time zone) and `DELETE /api/reports/schedules/{period}` (404 when missing).
- Runs on the 1st of the month (quarter: Jan/Apr/Jul/Oct, year: 1 January) at the user's time of day and time zone. The period to report comes from the user's local date at run time.
- Report data ranges are still UTC calendar dates.
- A run delayed by downtime still reports the right period; a period missed for a whole period is skipped.
- At the 50-report limit the run generates nothing and notifies the user. Reports are never deleted automatically.
- See [Notifications.md](Notifications.md#report-ready) for the notification.

## Limits

- Dates are UTC; no timezone conversion.
- Mixed currencies are summed in the first pocket's currency (default EUR). There is no exchange rate conversion.
- Each user keeps up to 50 stored reports.
- EPPlus runs under its non-commercial personal license (`ExcelPackage.License.SetNonCommercialPersonal`).
