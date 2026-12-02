import { useState } from 'react';
import { StyleSheet, Switch, View } from 'react-native';
import { useTranslation } from 'react-i18next';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { Card } from '../../src/components/ui/Card';
import { Badge } from '../../src/components/ui/Badge';
import { colors, spacing } from '../../src/theme/tokens';

export default function Dashboard() {
  const { t } = useTranslation();
  const [available, setAvailable] = useState(false);
  return (
    <Screen>
      <AppText style={styles.title}>{t('dashboard')}</AppText>
      <Card style={styles.availability}>
        <View>
          <AppText style={styles.cardTitle}>{t('availability')}</AppText>
          <AppText style={styles.detail}>
            {available ? t('visibleForMissions') : t('notAcceptingMissions')}
          </AppText>
        </View>
        <Switch
          value={available}
          onValueChange={setAvailable}
          trackColor={{ false: colors.border, true: colors.forest }}
        />
      </Card>
      <Card style={styles.card}>
        <Badge label={t('noActiveBooking')} tone="neutral" />
        <AppText style={styles.cardTitle}>{t('activeBooking')}</AppText>
        <AppText style={styles.detail}>{t('noActiveBooking')}</AppText>
      </Card>
      <Card style={styles.card}>
        <Badge label={t('walletUnavailable')} tone="warning" />
        <AppText style={styles.cardTitle}>{t('earnings')}</AppText>
        <AppText style={styles.detail}>{t('earningsUnavailable')}</AppText>
      </Card>
    </Screen>
  );
}
const styles = StyleSheet.create({
  title: {
    fontSize: 28,
    fontWeight: '800',
    color: colors.forest,
    marginBottom: 16,
  },
  availability: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', marginBottom: spacing.md },
  card: { marginBottom: spacing.md },
  cardTitle: { color: colors.forestDark, fontSize: 18, fontWeight: '800', marginTop: spacing.sm },
  detail: { color: colors.muted, lineHeight: 21, marginTop: spacing.xs },
});
