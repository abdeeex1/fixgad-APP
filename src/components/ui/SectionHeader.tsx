import { StyleSheet, Text, View, ViewStyle } from 'react-native';
import { colors, spacing } from '../../theme/tokens';

type Props = {
  title: string;
  subtitle?: string;
  style?: ViewStyle;
};

export function SectionHeader({ title, subtitle, style }: Props) {
  return (
    <View style={[styles.header, style]}>
      <Text style={styles.title}>{title}</Text>
      {subtitle ? <Text style={styles.subtitle}>{subtitle}</Text> : null}
    </View>
  );
}

const styles = StyleSheet.create({
  header: { marginBottom: spacing.md },
  title: { color: colors.forestDark, fontSize: 20, fontWeight: '800' },
  subtitle: { color: colors.muted, fontSize: 14, marginTop: spacing.xs },
});
