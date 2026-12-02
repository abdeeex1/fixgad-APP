import { StyleSheet, Text, View } from 'react-native';
import { colors, radius, spacing } from '../../theme/tokens';

type Props = {
  label: string;
  tone?: 'neutral' | 'success' | 'warning' | 'danger';
};

export function Badge({ label, tone = 'neutral' }: Props) {
  return (
    <View
      style={[
        styles.badge,
        tone === 'success' && styles.success,
        tone === 'warning' && styles.warning,
        tone === 'danger' && styles.danger,
      ]}
    >
      <Text
        style={[
          styles.text,
          tone === 'success' && styles.successText,
          tone === 'warning' && styles.warningText,
          tone === 'danger' && styles.dangerText,
        ]}
      >
        {label}
      </Text>
    </View>
  );
}

const styles = StyleSheet.create({
  badge: {
    alignSelf: 'flex-start',
    borderRadius: radius.pill,
    backgroundColor: colors.border,
    paddingHorizontal: spacing.sm,
    paddingVertical: spacing.xs,
  },
  success: { backgroundColor: '#DDEADF' },
  warning: { backgroundColor: '#F1E2C8' },
  danger: { backgroundColor: '#F2D8D3' },
  text: { color: colors.charcoal, fontSize: 12, fontWeight: '800' },
  successText: { color: colors.forest },
  warningText: { color: colors.warning },
  dangerText: { color: colors.danger },
});
