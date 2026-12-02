import { useTranslation } from 'react-i18next';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { Card } from '../../src/components/ui/Card';
import { Badge } from '../../src/components/ui/Badge';
import { StyleSheet } from 'react-native';
import { colors, spacing } from '../../src/theme/tokens';

export default function Messages() {
  const { t } = useTranslation();
  return (
    <Screen>
      <AppText style={styles.title}>{t('messages')}</AppText>
      <Card>
        <Badge label={t('unavailable')} tone="warning" />
        <AppText style={styles.emptyTitle}>{t('noConversations')}</AppText>
        <AppText style={styles.detail}>
          {t('messagingUnavailable')}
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
  emptyTitle: { color: colors.forestDark, fontSize: 18, fontWeight: '800', marginTop: spacing.md },
  detail: { color: colors.muted, lineHeight: 21, marginTop: spacing.sm },
});
