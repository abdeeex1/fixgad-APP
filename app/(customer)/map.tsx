import { useTranslation } from 'react-i18next';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { StyleSheet, View } from 'react-native';
import { colors, radius, spacing } from '../../src/theme/tokens';
import { Card } from '../../src/components/ui/Card';
import { Badge } from '../../src/components/ui/Badge';

export default function CustomerMap() {
  const { t } = useTranslation();
  return (
    <Screen>
      <AppText style={styles.title}>{t('map')}</AppText>
      <View style={styles.map}>
        <View style={styles.pin}>
          <AppText style={styles.pinText}>{t('mapArea')}</AppText>
        </View>
      </View>
      <Card style={styles.card}>
        <Badge label={t('mapUnavailable')} tone="warning" />
        <AppText style={styles.detail}>
          {t('mapSetupDetail')}
        </AppText>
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
  map: { height: 260, borderRadius: radius.lg, backgroundColor: '#E6E1D3', borderWidth: 1, borderColor: colors.border, alignItems: 'center', justifyContent: 'center' },
  pin: { backgroundColor: colors.forest, borderRadius: radius.pill, paddingHorizontal: spacing.md, paddingVertical: spacing.sm },
  pinText: { color: colors.white, fontWeight: '800' },
  card: { marginTop: spacing.md },
  detail: { color: colors.muted, lineHeight: 21, marginTop: spacing.sm },
});
