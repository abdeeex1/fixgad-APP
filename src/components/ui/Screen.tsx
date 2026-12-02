import { PropsWithChildren } from 'react';
import { SafeAreaView, StyleSheet, ViewStyle } from 'react-native';
import { colors, spacing } from '../../theme/tokens';

export function Screen({
  children,
  style,
}: PropsWithChildren<{ style?: ViewStyle }>) {
  return <SafeAreaView style={[styles.safe, style]}>{children}</SafeAreaView>;
}
const styles = StyleSheet.create({
  safe: {
    flex: 1,
    backgroundColor: colors.cream,
    paddingHorizontal: spacing.lg,
    paddingVertical: spacing.lg,
  },
});
