import { StyleSheet } from 'react-native';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { Card } from '../../src/components/ui/Card';
import { Badge } from '../../src/components/ui/Badge';
import { colors, spacing } from '../../src/theme/tokens';

export default function HrayfiMessages() {
  return (
    <Screen>
      <AppText style={styles.title}>Messages</AppText>
      <Card>
        <Badge label="Unavailable" tone="warning" />
        <AppText style={styles.emptyTitle}>No conversations</AppText>
        <AppText style={styles.detail}>
          Chat becomes available only for the appropriate active booking stage.
        </AppText>
      </Card>
    </Screen>
  );
}

const styles = StyleSheet.create({
  title: { color: colors.forest, fontSize: 28, fontWeight: '800', marginBottom: spacing.lg },
  emptyTitle: { color: colors.forestDark, fontSize: 18, fontWeight: '800', marginTop: spacing.md },
  detail: { color: colors.muted, lineHeight: 21, marginTop: spacing.sm },
});
