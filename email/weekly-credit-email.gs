// Weekly email with the app's estimated AI credit. Runs in your own Google account and emails only you.
// 1. Put your household code between the quotes below.  2. Save.  3. Choose "setup" at the top and click Run.
const HOUSEHOLD_CODE = 'PUT-YOUR-CODE-HERE';

function setup() {
  sendCreditEmail(); // a first email right away, as a test
  ScriptApp.getProjectTriggers().forEach(t => ScriptApp.deleteTrigger(t));
  ScriptApp.newTrigger('sendCreditEmail').timeBased().onWeekDay(ScriptApp.WeekDay.SUNDAY).atHour(9)
    .inTimezone('Asia/Jerusalem').create();
}

function sendCreditEmail() {
  const r = UrlFetchApp.fetch('https://qbpudagybniwztlkbfgo.supabase.co/rest/v1/rpc/food_credit', {
    method: 'post', contentType: 'application/json', muteHttpExceptions: true,
    headers: { apikey: 'sb_publishable_a1s-m6k12Dis2cy42s4wSw_8BasdbcQ' },
    payload: JSON.stringify({ p_code: HOUSEHOLD_CODE.trim() }),
  });
  const ok = r.getResponseCode() === 200;
  const c = ok ? JSON.parse(r.getContentText()) : null;
  const usd = n => '$' + Number(n).toFixed(2);
  const subject = !ok ? 'Food app: could not check your AI credit'
    : `Food app: about ${usd(c.left)} AI credit left${c.left < 1 ? ' (running low)' : ''}`;
  const body = !ok ? 'The check failed. Your Supabase project may be paused, or the household code is wrong.\n\n' + r.getContentText()
    : `Estimated credit left: ${usd(c.left)}\nSpent in the last 7 days: ${usd(c.week_cost)} (${c.week_calls} AI requests)\n\n` +
      'This counts only what the food app used. Your exact balance:\nhttps://platform.claude.com/settings/billing\n\n' +
      'If it differs, or after you add credit, update it at the bottom of the recipes tab in the app.';
  MailApp.sendEmail(Session.getEffectiveUser().getEmail(), subject, body);
}
