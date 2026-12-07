import { memo, useEffect, type ReactElement } from 'react';
import { StyleSheet, Text, View } from 'react-native';
import Animated, { useAnimatedStyle, useSharedValue, withRepeat, withSequence, withTiming } from 'react-native-reanimated';

import I18n from '../i18n';
import { useAppSelector } from '../lib/hooks/useAppSelector';
import HayChatMark from '../containers/HayChatMark';

const styles = StyleSheet.create({
  container: { flex: 1, justifyContent: 'center', alignItems: 'center', backgroundColor: '#0B1530' },
  mark: { width: 154, height: 112, alignItems: 'center', justifyContent: 'center' },
  wordmark: { marginTop: 8, fontSize: 29, fontWeight: '800', letterSpacing: 1.2, color: '#FFFFFF' },
  brandAccent: { color: '#27C2F4' },
  tagline: { marginTop: 9, fontSize: 13, letterSpacing: 0.25, color: '#C9D6E8' },
  status: { marginTop: 25, fontSize: 13, color: '#A8B8D0', textAlign: 'center', paddingHorizontal: 28 }
});

const AuthLoadingView = memo((): ReactElement => {
  const text = useAppSelector(state => state.app.text);
  const pulse = useSharedValue(0);

  useEffect(() => {
    pulse.set(withRepeat(withSequence(withTiming(1, { duration: 850 }), withTiming(0, { duration: 850 })), -1));
    return () => pulse.set(0);
  }, [pulse]);

  const animatedStyle = useAnimatedStyle(() => ({
    transform: [{ scale: 0.985 + pulse.value * 0.03 }]
  }));

  return (
    <View style={styles.container}>
      <Animated.View style={[styles.mark, animatedStyle]}>
        <HayChatMark width={145} height={103} />
      </Animated.View>
      <Text style={styles.wordmark}>HAY<Text style={styles.brandAccent}>CHAT</Text></Text>
      <Text style={styles.tagline}>Özgürce konuş. Güvende kal.</Text>
      {text ? <Text style={styles.status}>{text}{'\n'}{I18n.t('Please_wait')}</Text> : null}
    </View>
  );
});

export default AuthLoadingView;
