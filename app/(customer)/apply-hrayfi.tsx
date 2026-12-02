import { useEffect, useState } from 'react';
import {
  Image,
  Pressable,
  ScrollView,
  StyleSheet,
  View,
} from 'react-native';
import { useRouter } from 'expo-router';
import * as ImagePicker from 'expo-image-picker';
import { useTranslation } from 'react-i18next';
import { Screen } from '../../src/components/ui/Screen';
import { AppText } from '../../src/components/ui/AppText';
import { Card } from '../../src/components/ui/Card';
import { Input } from '../../src/components/ui/Input';
import { Button } from '../../src/components/ui/Button';
import { SectionHeader } from '../../src/components/ui/SectionHeader';
import { colors, radius, spacing } from '../../src/theme/tokens';
import { useAuth } from '../../src/context/AuthContext';
import {
  marketplace,
  ServiceCatalogCategory,
} from '../../src/services/marketplace';
import {
  uploadVerificationDocument,
  VerificationDocumentKind,
} from '../../src/services/verification';

type IdSide = 'cin_front' | 'cin_back';
type IdCapture = { uri: string; base64?: string };

export default function ApplyHrayfi() {
  const router = useRouter();
  const { t, i18n } = useTranslation();
  const { saveHrayfiApplicationDraft, applyForHrayfi } = useAuth();
  const [categories, setCategories] = useState<ServiceCatalogCategory[]>([]);
  const [catalogError, setCatalogError] = useState<string | null>(null);
  const [legalName, setLegalName] = useState('');
  const [phone, setPhone] = useState('');
  const [city, setCity] = useState('');
  const [profession, setProfession] = useState('');
  const [yearsExperience, setYearsExperience] = useState('');
  const [categoryId, setCategoryId] = useState<string | null>(null);
  const [tradeId, setTradeId] = useState<string | null>(null);
  const [motivation, setMotivation] = useState('');
  const [idPhotos, setIdPhotos] = useState<Record<IdSide, IdCapture | null>>({
    cin_front: null,
    cin_back: null,
  });
  const [submitted, setSubmitted] = useState<{
    reference: string;
    submittedAt: string | null;
  } | null>(null);
  const [submitError, setSubmitError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  useEffect(() => {
    void marketplace.catalog
      .list()
      .then((response) => {
        setCategories(response.categories);
        if (response.status.state === 'unavailable') {
          setCatalogError(response.status.detail);
        }
      })
      .catch((error: unknown) => {
        setCatalogError(
          error instanceof Error ? error.message : t('unknownError'),
        );
      });
  }, [t]);

  const getName = (item: {
    nameEn: string;
    nameFr: string;
    nameAr: string;
  }) =>
    i18n.language === 'ar'
      ? item.nameAr
      : i18n.language === 'fr'
        ? item.nameFr
        : item.nameEn;

  const captureIdSide = async (side: IdSide) => {
    setSubmitError(null);
    try {
      const permission = await ImagePicker.requestCameraPermissionsAsync();
      if (!permission.granted) {
        setSubmitError(t('cameraPermissionRequired'));
        return;
      }

      const capture = await ImagePicker.launchCameraAsync({
        mediaTypes: ['images'],
        quality: 0.8,
        allowsEditing: false,
        base64: true,
      });
      if (!capture.canceled && capture.assets[0]) {
        setIdPhotos((current) => ({
          ...current,
          [side]: {
            uri: capture.assets[0].uri,
            base64: capture.assets[0].base64,
          },
        }));
      }
    } catch (error) {
      setSubmitError(
        error instanceof Error ? error.message : t('unknownError'),
      );
    }
  };

  const submit = async () => {
    setSubmitError(null);
    if (!categoryId || !tradeId) {
      setSubmitError(t('chooseService'));
      return;
    }
    if (!idPhotos.cin_front || !idPhotos.cin_back) {
      setSubmitError(t('captureBothIdSides'));
      return;
    }

    const experience = Number(yearsExperience);
    if (!Number.isInteger(experience) || experience < 0 || experience > 60) {
      setSubmitError(t('experienceInvalid'));
      return;
    }

    setSubmitting(true);
    try {
      const draftError = await saveHrayfiApplicationDraft({
        legalName,
        phone,
        city,
        profession,
        yearsExperience: experience,
        categoryId,
        tradeId,
      });
      if (draftError) {
        setSubmitError(draftError);
        return;
      }

      const documentKinds: IdSide[] = ['cin_front', 'cin_back'];
      for (const kind of documentKinds) {
        const photo = idPhotos[kind];
        if (!photo?.uri) {
          setSubmitError(t('captureBothIdSides'));
          return;
        }
        const uploadError = await uploadVerificationDocument(
          kind satisfies VerificationDocumentKind,
          photo.uri,
          photo.base64,
        );
        if (uploadError) {
          setSubmitError(uploadError);
          return;
        }
      }

      const result = await applyForHrayfi(motivation);
      if (result.error) {
        setSubmitError(result.error);
        return;
      }
      if (result.reference) {
        setSubmitted({
          reference: result.reference,
          submittedAt: result.submittedAt,
        });
      }
    } catch (error) {
      setSubmitError(
        error instanceof Error ? error.message : t('unknownError'),
      );
    } finally {
      setSubmitting(false);
    }
  };

  const renderIdCapture = (side: IdSide, label: string) => (
    <Card key={side} style={styles.documentCard}>
      <AppText style={styles.documentTitle}>{label}</AppText>
      {idPhotos[side] ? (
        <Image source={{ uri: idPhotos[side]?.uri }} style={styles.preview} />
      ) : (
        <AppText style={styles.detail}>{t('noIdPhoto')}</AppText>
      )}
      <Button
        label={idPhotos[side] ? t('retakePhoto') : t('takePhoto')}
        variant="secondary"
        onPress={() => captureIdSide(side)}
        disabled={submitting || submitted !== null}
        style={styles.captureButton}
      />
    </Card>
  );

  const selectedCategory = categories.find((item) => item.id === categoryId);
  const availableTrades = selectedCategory?.trades ?? [];

  return (
    <Screen style={{ paddingVertical: 0 }}>
      <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
        <AppText style={styles.title}>{t('applyHrayfi')}</AppText>
        <AppText style={styles.detail}>{t('verificationPrivacy')}</AppText>

        <SectionHeader title={t('personalInformation')} style={styles.section} />
        <View style={styles.fields}>
          <Input
            value={legalName}
            onChangeText={setLegalName}
            placeholder={t('legalName')}
            editable={!submitting && submitted === null}
          />
          <Input
            value={phone}
            onChangeText={setPhone}
            placeholder={t('phone')}
            keyboardType="phone-pad"
            editable={!submitting && submitted === null}
          />
          <Input
            value={city}
            onChangeText={setCity}
            placeholder={t('city')}
            editable={!submitting && submitted === null}
          />
          <Input
            value={profession}
            onChangeText={setProfession}
            placeholder={t('profession')}
            editable={!submitting && submitted === null}
          />
          <Input
            value={yearsExperience}
            onChangeText={setYearsExperience}
            placeholder={t('experience')}
            keyboardType="number-pad"
            editable={!submitting && submitted === null}
          />
        </View>

        <SectionHeader title={t('chooseServiceCategory')} style={styles.section} />
        {catalogError ? <AppText style={styles.error}>{catalogError}</AppText> : null}
        <View style={styles.choices}>
          {categories.map((category) => (
            <Pressable
              key={category.id}
              onPress={() => {
                setCategoryId(category.id);
                setTradeId(null);
              }}
              disabled={submitting || submitted !== null}
              style={[
                styles.choice,
                category.id === categoryId && styles.choiceSelected,
              ]}
            >
              <AppText
                style={[
                  styles.choiceText,
                  category.id === categoryId && styles.choiceTextSelected,
                ]}
              >
                {getName(category)}
              </AppText>
            </Pressable>
          ))}
        </View>

        {categoryId ? (
          <>
            <SectionHeader title={t('chooseTrade')} style={styles.section} />
            <View style={styles.choices}>
              {availableTrades.map((trade) => (
                <Pressable
                  key={trade.id}
                  onPress={() => setTradeId(trade.id)}
                  disabled={submitting || submitted !== null}
                  style={[
                    styles.choice,
                    trade.id === tradeId && styles.choiceSelected,
                  ]}
                >
                  <AppText
                    style={[
                      styles.choiceText,
                      trade.id === tradeId && styles.choiceTextSelected,
                    ]}
                  >
                    {getName(trade)}
                  </AppText>
                </Pressable>
              ))}
            </View>
          </>
        ) : null}

        <SectionHeader title={t('identityDocuments')} style={styles.section} />
        <AppText style={styles.detail}>{t('cameraInstructions')}</AppText>
        <View style={styles.idCards}>
          {renderIdCapture('cin_front', t('cinFront'))}
          {renderIdCapture('cin_back', t('cinBack'))}
        </View>

        <SectionHeader title={t('motivation')} style={styles.section} />
        <Input
          value={motivation}
          onChangeText={setMotivation}
          placeholder={t('motivationPlaceholder')}
          multiline
          textAlignVertical="top"
          style={styles.motivation}
          editable={!submitting && submitted === null}
        />

        {submitted ? (
          <Card style={styles.statusCard}>
            <AppText style={styles.statusTitle}>{t('applicationSubmitted')}</AppText>
            <AppText style={styles.detail}>
              {t('applicationReference')}: {submitted.reference}
            </AppText>
            {submitted.submittedAt ? (
              <AppText style={styles.detail}>
                {t('submissionDate')}:{' '}
                {new Date(submitted.submittedAt).toLocaleDateString()}
              </AppText>
            ) : null}
          </Card>
        ) : null}
        {submitError ? <AppText style={styles.error}>{submitError}</AppText> : null}
        <Button
          label={submitting ? t('submittingApplication') : t('submitApplication')}
          onPress={submit}
          disabled={submitted !== null || submitting}
        />
        <Button
          label={t('back')}
          variant="ghost"
          onPress={() => router.back()}
          disabled={submitting}
        />
      </ScrollView>
    </Screen>
  );
}

const styles = StyleSheet.create({
  content: { paddingVertical: spacing.lg },
  title: {
    color: colors.forestDark,
    fontSize: 28,
    fontWeight: '800',
    marginBottom: spacing.md,
  },
  detail: { color: colors.muted, lineHeight: 21, marginTop: spacing.sm },
  section: { marginTop: spacing.lg },
  fields: { gap: spacing.sm },
  choices: { flexDirection: 'row', flexWrap: 'wrap', gap: spacing.sm },
  choice: {
    minHeight: 44,
    justifyContent: 'center',
    borderRadius: radius.pill,
    borderWidth: 1,
    borderColor: colors.border,
    backgroundColor: colors.creamLight,
    paddingHorizontal: spacing.md,
  },
  choiceSelected: { backgroundColor: colors.forest, borderColor: colors.forest },
  choiceText: { color: colors.forest, fontWeight: '700' },
  choiceTextSelected: { color: colors.white },
  idCards: { gap: spacing.md, marginTop: spacing.sm },
  documentCard: { gap: spacing.sm },
  documentTitle: { color: colors.forestDark, fontWeight: '800' },
  preview: {
    width: '100%',
    height: 190,
    borderRadius: radius.md,
    backgroundColor: colors.cream,
  },
  captureButton: { marginTop: spacing.xs },
  motivation: { height: 112, paddingTop: spacing.md },
  statusCard: { marginVertical: spacing.md },
  statusTitle: { color: colors.forestDark, fontWeight: '800', fontSize: 17 },
  error: { color: colors.danger, marginVertical: spacing.md },
});
