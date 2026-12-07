import React from 'react';
import Svg, { Path, Ellipse } from 'react-native-svg';

type Props = { width?: number; height?: number };

const HayChatMark = ({ width = 112, height = 88 }: Props) => (
  <Svg width={width} height={height} viewBox="0 0 240 170">
    <Path d="M12 18h28v54h62V18h28v134h-28V98H40v54H12z" fill="#FFFFFF" stroke="#FFFFFF" strokeLinejoin="round" strokeWidth={3}/>
    <Path d="M174 12c-43 0-72 29-72 73s29 73 72 73c22 0 41-8 55-22l-18-20c-10 10-22 15-37 15-26 0-44-18-44-46s18-46 44-46c15 0 27 5 37 15l18-20c-14-14-33-22-55-22z" fill="#27C2F4"/>
    <Path d="M122 143l-5 24 31-23" fill="#27C2F4"/>
    <Ellipse cx="169" cy="84" rx="34" ry="26" fill="#0B1530"/>
    <Ellipse cx="157" cy="84" rx="4.8" ry="7.5" fill="#FFFFFF"/>
    <Ellipse cx="181" cy="84" rx="4.8" ry="7.5" fill="#FFFFFF"/>
  </Svg>
);

export default HayChatMark;
