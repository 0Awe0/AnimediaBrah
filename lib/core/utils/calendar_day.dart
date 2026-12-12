/// A calendar date expressed as days since the Unix epoch. Measuring local
/// dates on a UTC calendar keeps daylight-saving changes out of day arithmetic.
int calendarDay(DateTime local) =>
    DateTime.utc(local.year, local.month, local.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;
