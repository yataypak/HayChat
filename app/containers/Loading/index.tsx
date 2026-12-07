import { useEffect, useRef, useState, type ReactElement } from 'react';
import { StyleSheet, View, PixelRatio, TouchableWithoutFeedback } from 'react-native';
import Animated, {
  cancelAnimation,
  Extrapolate,
  interpolate,
  useAnimatedStyle,
  useSharedValue,
  withRepeat,
  withSequence,
  withTiming
} from 'react-native-reanimated';

import HayChatMark from '~/containers/HayChatMark';
import { useTheme } from '~/theme';
import EventEmitter from '~/lib/methods/helpers/events';

const LOADING_EVENT = 'LOADING_EVENT';
export const LOADING_TEST_ID = 'loading';
export const LOADING_BUTTON_TEST_ID = 'loading-button';
export const LOADING_IMAGE_TEST_ID = 'loading-image';

const styles = StyleSheet.create({
  container: { flex: 1, alignItems: 'center', justifyContent: 'center' },
  mark: { width: PixelRatio.get() * 58, height: PixelRatio.get() * 44, alignItems: 'center', justifyContent: 'center' }
});

interface ILoadingEvent { visible: boolean; onCancel?: null | Function; }

export const sendLoadingEvent = ({ visible, onCancel }: ILoadingEvent): void =>
  EventEmitter.emit(LOADING_EVENT, { visible, onCancel });

const Loading = (): ReactElement | null => {
  const [visible, setVisible] = useState(false);
  const onCancelRef = useRef<null | Function>(null);
  const opacity = useSharedValue(0);
  const scale = useSharedValue(0);
  const { colors } = useTheme();

  const reset = () => {
    cancelAnimation(scale);
    cancelAnimation(opacity);
    setVisible(false);
    onCancelRef.current = null;
  };

  const onEventReceived = ({ visible: nextVisible, onCancel: nextOnCancel = null }: ILoadingEvent) => {
    if (nextVisible) {
      if (!visible) {
        setVisible(true);
        opacity.set(0);
        scale.set(0);
        opacity.set(withTiming(1, { duration: 220 }));
        scale.set(withRepeat(withSequence(withTiming(1, { duration: 520 }), withTiming(0, { duration: 520 })), -1));
      }
      if (nextOnCancel) onCancelRef.current = nextOnCancel;
    } else {
      setVisible(false);
      reset();
    }
  };

  useEffect(() => {
    const listener = EventEmitter.addEventListener(LOADING_EVENT, onEventReceived);
    return () => EventEmitter.removeListener(LOADING_EVENT, listener);
  }, [visible]);

  const onCancelHandler = () => {
    if (!onCancelRef.current) return;
    onCancelRef.current();
    setVisible(false);
    reset();
  };

  const animatedOpacity = useAnimatedStyle(() => ({
    opacity: interpolate(opacity.value, [0, 1], [0, colors.backdropOpacity], Extrapolate.CLAMP)
  }));
  const animatedScale = useAnimatedStyle(() => ({
    transform: [{ scale: interpolate(scale.value, [0, 1], [0.94, 1.04], Extrapolate.CLAMP) }]
  }));

  if (!visible) return null;
  return (
    <View style={StyleSheet.absoluteFill} testID={LOADING_TEST_ID}>
      <TouchableWithoutFeedback onPress={onCancelHandler} testID={LOADING_BUTTON_TEST_ID}>
        <View style={styles.container}>
          <Animated.View style={[{ ...StyleSheet.absoluteFill, backgroundColor: colors.backdropColor }, animatedOpacity]} />
          <Animated.View style={[styles.mark, animatedScale]} testID={LOADING_IMAGE_TEST_ID}>
            <HayChatMark width={PixelRatio.get() * 58} height={PixelRatio.get() * 44} />
          </Animated.View>
        </View>
      </TouchableWithoutFeedback>
    </View>
  );
};

export default Loading;
