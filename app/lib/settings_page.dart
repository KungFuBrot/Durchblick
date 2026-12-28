import 'package:material_ui/material_ui.dart';

import 'charts.dart';
import 'data.dart';
import 'profile.dart';
import 'texts.dart';
import 'ui.dart';

/// Must match `version` in pubspec.yaml; a test checks that.
const appVersion = '1.6.0';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.data, required this.profile});

  final AppData data;
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final t = Texts.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t('Einstellungen', 'Settings'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Text(t('Sprache', 'Language'), style: titleText),
          const SizedBox(height: 10),
          Choice<Lang?>(
            selected: profile.lang,
            options: {null: t('Wie das Handy', 'Like the phone'), Lang.de: 'Deutsch', Lang.en: 'English'},
            onChanged: (lang) => profile.lang = lang,
          ),
          if (!t.german)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text('Descriptions of votes and news from the Bundestag are only available in German.', style: mutedText),
            ),
          const SizedBox(height: 24),
          Text(t('Datenschutz', 'Privacy'), style: titleText),
          const SizedBox(height: 6),
          Text(
            t(
              'Kein Konto, kein Tracking, keine Werbung. Deine Angaben im Leistungs-Check werden weder gespeichert noch gesendet. Die Auswahl unter „Für mich“ bleibt auf dem Gerät und wird nur gespeichert, wenn du das einschaltest.',
              'No account, no tracking, no ads. What you enter in the benefits check is neither saved nor sent. Your choice under “For me” stays on the device and is only saved if you turn that on.',
            ),
            style: const TextStyle(height: 1.5),
          ),
          const SizedBox(height: 8),
          Text(
            t(
              'Die App lädt nur ihre Datendateien von der Durchblick-Website bei GitHub. Dabei sieht GitHub wie bei jedem Seitenaufruf die Internetadresse des Geräts.',
              "The app only downloads its data files from the Durchblick website at GitHub. As with every website, GitHub sees the device's internet address.",
            ),
            style: mutedText,
          ),
          const SizedBox(height: 24),
          Text(t('Stand der Daten', 'Data as of'), style: titleText),
          const SizedBox(height: 6),
          Text(
            [
              '${t('Abstimmungen', 'Votes')}: ${t.longDate(data.politicsDate)}',
              '${t('Wirtschaft', 'Economy')}: ${t.longDate(data.economyDate)}',
              '${t('Leistungsregeln', 'Benefit rules')}: ${t.longDate(data.rules.asOf)}',
            ].join('\n'),
            style: const TextStyle(height: 1.6),
          ),
          const SizedBox(height: 24),
          Text(t('Gestrichelte Linien in den Diagrammen', 'Dashed lines in the charts'), style: titleText),
          const SizedBox(height: 4),
          Text(eventText(t), style: const TextStyle(height: 1.45)),
          const SizedBox(height: 24),
          Text(t('Quellen', 'Sources'), style: titleText),
          const LinkButton('abgeordnetenwatch.de (CC0)', 'https://www.abgeordnetenwatch.de/bundestag/21/abstimmungen'),
          const LinkButton('Deutscher Bundestag', 'https://www.bundestag.de'),
          const LinkButton('Eurostat', 'https://ec.europa.eu/eurostat'),
          LinkButton(t('Statistisches Bundesamt', 'Federal Statistical Office'), 'https://www.destatis.de'),
          const LinkButton('Deutsche Bundesbank', 'https://www.bundesbank.de'),
          LinkButton(t('Europäische Kommission (AMECO)', 'European Commission (AMECO)'), 'https://economy-finance.ec.europa.eu/economic-research-and-databases/economic-databases/ameco-database_en'),
          const LinkButton('OECD', 'https://www.oecd.org/en/data/indicators/share-prices.html'),
          LinkButton(t('Europäische Zentralbank', 'European Central Bank'), 'https://data.ecb.europa.eu/data/datasets/DWA'),
          const LinkButton('World Inequality Database', 'https://wid.world'),
          LinkButton(t('Internationaler Währungsfonds', 'International Monetary Fund'), 'https://data.imf.org'),
          LinkButton(t('Bundesagentur für Arbeit, Statistik', 'Federal Employment Agency, statistics'), 'https://statistik.arbeitsagentur.de'),
          const LinkButton('Indeed Hiring Lab (CC BY 4.0)', 'https://github.com/hiring-lab/job_postings_tracker'),
          const LinkButton('Epoch AI (CC BY 4.0)', 'https://epoch.ai/benchmarks'),
          const LinkButton('METR (CC BY 4.0)', 'https://metr.org/time-horizons/'),
          const LinkButton('gesetze-im-internet.de', 'https://www.gesetze-im-internet.de'),
          const SizedBox(height: 16),
          Row(
            children: [
              const EyeMark(size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  t('Durchblick $appVersion\nPrivates Projekt ohne Verbindung zu Parteien oder Behörden.', 'Durchblick $appVersion\nA private project with no ties to parties or authorities.'),
                  style: const TextStyle(height: 1.45),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const LinkButton('Website', '$siteUrl/'),
          LinkButton(t('Neue Versionen und Quellcode', 'New versions and source code'), '$repoUrl/releases'),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
              onPressed: () => showLicensePage(context: context, applicationName: 'Durchblick', applicationVersion: appVersion),
              icon: const Icon(Icons.description_outlined, size: 18),
              label: Text(t('Lizenzen der verwendeten Software', 'Licences of the software used')),
            ),
          ),
        ],
      ),
    );
  }
}
