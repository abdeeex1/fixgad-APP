import { StyleSheet, TextInput, TextInputProps } from 'react-native';
import { colors, radius, spacing } from '../../theme/tokens';

export function Input(props: TextInputProps) {
  return (
    <TextInput
      {...props}
      accessibilityLabel={props.accessibilityLabel ?? props.placeholder}
      placeholderTextColor={colors.muted}
      style={[styles.input, props.style]}
    />
  );
}

const styles = StyleSheet.create({
  input: {
    minHeight: 52,
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: radius.md,
    paddingHorizontal: spacing.md,
    backgroundColor: colors.white,
    color: colors.charcoal,
  },
});
