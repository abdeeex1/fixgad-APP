import { Text, TextProps } from 'react-native';
import { colors } from '../../theme/tokens';

export function AppText({ style, ...props }: TextProps) {
  return (
    <Text
      {...props}
      style={[{ color: colors.charcoal, fontSize: 16 }, style]}
    />
  );
}
