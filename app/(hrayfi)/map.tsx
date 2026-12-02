import { useTranslation } from 'react-i18next';
import { View, StyleSheet } from 'react-native';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { Card } from '../../src/components/ui/Card';
import { Badge } from '../../src/components/ui/Badge';
import { colors, radius, spacing } from '../../src/theme/tokens';

export default function HrayfiMap() {
  const { t } = useTranslation();
  return (
    <Screen>
      <AppText style={styles.title}>{t('map')}</AppText>
      <View style={styles.map}>
        <View style={styles.radius}>
          <AppText style={styles.radiusText}>{t('serviceArea')}</AppText>
        </View>
      </View>
      <Card style={styles.card}>
        <Badge label={t('locationUnavailable')} tone="warning" />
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
  radius: { width: 150, height: 150, borderRadius: 75, borderWidth: 2, borderColor: colors.terracotta, backgroundColor: 'rgba(198,107,78,0.10)', alignItems: 'center', justifyContent: 'center' },
  radiusText: { color: colors.terracottaDark, fontWeight: '800' },
  card: { marginTop: spacing.md },
  detail: { color: colors.muted, lineHeight: 21, marginTop: spacing.sm },
});
