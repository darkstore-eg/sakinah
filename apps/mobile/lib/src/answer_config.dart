/// The answer service this build talks to, and the token it presents.
///
/// The token is a client token on purpose: it identifies the app to the
/// service and is meant to live in the build, exactly like the app id of any
/// client. The model key is not here and never will be — it stays in the
/// worker, which is the only thing that talks to the model.
///
/// Both can be overridden at build time (`--dart-define=SAKINA_ANSWER_URL=…`,
/// `--dart-define=SAKINA_ANSWER_TOKEN=…`), so a different deployment needs a
/// build flag and not a code change.
const String kAnswerBaseUrl = String.fromEnvironment(
  'SAKINA_ANSWER_URL',
  defaultValue: 'https://sakinah-answer.upc-ahmed30.workers.dev',
);

const String kAnswerToken = String.fromEnvironment(
  'SAKINA_ANSWER_TOKEN',
  defaultValue: 'co7sE1k9gCTkitBrVCupBfo5KM5gplfy',
);
