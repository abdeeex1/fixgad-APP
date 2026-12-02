import { useRouter } from 'expo-router';
import { useEffect, useState } from 'react';
import { Pressable, ScrollView, StyleSheet, View } from 'react-native';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { Button } from '../../src/components/ui/Button';
import { Input } from '../../src/components/ui/Input';
import { Card } from '../../src/components/ui/Card';
import { Badge } from '../../src/components/ui/Badge';
import { colors, radius, spacing } from '../../src/theme/tokens';
import { useTranslation } from 'react-i18next';
import {
  marketplace,
  ServiceCatalogCategory,
} from '../../src/services/marketplace';

export default function CustomerHome() {
  const router = useRouter();
  const { t, i18n } = useTranslation();
  const [categories, setCategories] = useState<ServiceCatalogCategory[]>([]);
  const [catalogError, setCatalogError] = useState<string | null>(null);
  useEffect(() => {
    marketplace.catalog.list().then((response) => {
      setCategories(response.categories);
      if (response.status.state === 'unavailable') {
        setCatalogError(response.status.detail);
      }
    });
  }, []);
  return (
    <Screen style={{ paddingVertical: 0 }}>
      <ScrollView contentContainerStyle={styles.content}>
        <View style={styles.headerRow}>
          <View>
            <AppText style={styles.eyebrow}>{t('serviceArea')}</AppText>
            <AppText style={styles.title}>{t('requestService')}</AppText>
          </View>
          <Badge label={t('locationUnavailable')} tone="warning" />
        </View>
        <Input
          placeholder={t('searchService')}
          accessibilityLabel={t('searchService')}
          style={styles.search}
        />
        <View style={styles.mapPlaceholder}>
          <View style={styles.mapPin}>
            <AppText style={styles.pinText}>{t('serviceArea')}</AppText>
          </View>
          <AppText style={styles.mapNote}>{t('locationUnavailableDetail')}</AppText>
        </View>
        <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={styles.categories}>
          {categories.map((item) => (
            <Pressable
              key={item.id}
              style={styles.category}
              onPress={() => router.push('/(customer)/request')}
            >
              <AppText style={styles.categoryText}>
                {i18n.language === 'ar'
                  ? item.nameAr
                  : i18n.language === 'fr'
                    ? item.nameFr
                    : item.nameEn}
              </AppText>
            </Pressable>
          ))}
        </ScrollView>
        {catalogError ? (
          <AppText style={styles.mapNote}>{catalogError}</AppText>
        ) : null}
        <Card style={styles.actionCard}>
          <AppText style={styles.actionTitle}>{t('requestService')}</AppText>
          <AppText style={styles.actionDetail}>
            {t('requestServiceDetail')}
          </AppText>
          <Button
            label={t('requestService')}
            onPress={() => router.push('/(customer)/request')}
            style={{ marginTop: spacing.md }}
          />
        </Card>
      </ScrollView>
    </Screen>
  );
}
const styles = StyleSheet.create({
  content: { paddingVertical: spacing.lg },
  headerRow: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: spacing.md },
  eyebrow: { color: colors.terracottaDark, fontWeight: '800', fontSize: 13 },
  title: {
    fontSize: 25,
    fontWeight: '800',
    color: colors.forest,
    marginTop: spacing.xs,
  },
  search: { marginBottom: spacing.md },
  mapPlaceholder: {
    height: 210,
    borderRadius: radius.lg,
    backgroundColor: '#E6E1D3',
    borderWidth: 1,
    borderColor: colors.border,
    alignItems: 'center',
    justifyContent: 'center',
  },
  mapPin: { backgroundColor: colors.forest, borderRadius: radius.pill, paddingHorizontal: spacing.md, paddingVertical: spacing.sm },
  pinText: { color: colors.white, fontWeight: '800' },
  mapNote: { color: colors.muted, marginTop: spacing.sm, fontSize: 12 },
  categories: { gap: spacing.sm, paddingVertical: spacing.md },
  category: { borderRadius: radius.pill, borderWidth: 1, borderColor: colors.border, backgroundColor: colors.creamLight, paddingHorizontal: spacing.md, paddingVertical: spacing.sm },
  categoryText: { color: colors.forest, fontWeight: '700' },
  actionCard: {},
  actionTitle: { color: colors.forestDark, fontSize: 18, fontWeight: '800' },
  actionDetail: { color: colors.muted, lineHeight: 21, marginTop: spacing.sm },
});
