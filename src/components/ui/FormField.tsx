import { PropsWithChildren } from 'react';
import { StyleSheet, View, ViewStyle } from 'react-native';
import { AppText } from './AppText';
import { colors, spacing } from '../../theme/tokens';

type Props = PropsWithChildren<{
  label: string;
  hint?: string;
  error?: string;
  style?: ViewStyle;
}>;

export function FormField({ label, hint, error, style, children }: Props) {
  return (
    <View style={[styles.field, style]}>
      <AppText style={styles.label}>{label}</AppText>
      {hint ? <AppText style={styles.hint}>{hint}</AppText> : null}
      {children}
      {error ? (
        <AppText accessibilityRole="alert" style={styles.error}>
          {error}
        </AppText>
      ) : null}
    </View>
  );
}

const styles = StyleSheet.create({
  field: { gap: spacing.xs },
  label: { color: colors.forestDark, fontWeight: '800' },
  hint: { color: colors.muted, fontSize: 13 },
  error: { color: colors.danger, fontSize: 13 },
});
