import { useState } from 'react';
import { Box } from 'tgui-core/components';

export const ZONE_NAMES: Record<string, string> = {
  head: 'Голова',
  chest: 'Грудь',
  groin: 'Живот и пах',
  r_arm: 'Правая рука',
  l_arm: 'Левая рука',
  r_hand: 'Правая кисть',
  l_hand: 'Левая кисть',
  r_leg: 'Правая нога',
  l_leg: 'Левая нога',
  r_foot: 'Правая стопа',
  l_foot: 'Левая стопа',
  tail: 'Хвост',
  wing: 'Крылья',
};

// Coordinates in the front-facing 32×32 avatar, with the origin at top left.
const zones = [
  { zone: 'head', x: 8, y: 0, width: 16, height: 10 },
  { zone: 'chest', x: 11, y: 10, width: 10, height: 8 },
  { zone: 'groin', x: 11, y: 18, width: 10, height: 5 },
  { zone: 'r_arm', x: 6, y: 10, width: 5, height: 8 },
  { zone: 'l_arm', x: 21, y: 10, width: 5, height: 8 },
  { zone: 'r_hand', x: 6, y: 18, width: 5, height: 5 },
  { zone: 'l_hand', x: 21, y: 18, width: 5, height: 5 },
  { zone: 'r_leg', x: 9, y: 23, width: 7, height: 5 },
  { zone: 'l_leg', x: 16, y: 23, width: 7, height: 5 },
  { zone: 'r_foot', x: 8, y: 28, width: 8, height: 4 },
  { zone: 'l_foot', x: 16, y: 28, width: 8, height: 4 },
  { zone: 'tail', x: 23, y: 23, width: 9, height: 5 },
  { zone: 'wing', x: 0, y: 4, width: 6, height: 19 },
  { zone: 'wing', x: 26, y: 4, width: 6, height: 19 },
];

const percent = (pixels: number) => `${(pixels / 32) * 100}%`;

export function OutfitBodyPreview(props: {
  icon?: string;
  zone: string;
  zones: string[];
  onSelect: (zone: string) => void;
}) {
  const { icon, zone, onSelect } = props;
  const [hoveredZone, setHoveredZone] = useState('');
  const image = icon && `data:image/png;base64,${icon}`;

  return (
    <>
      <Box
        height="188px"
        style={{
          display: 'grid',
          placeItems: 'center',
          borderRadius: '6px',
          background: 'radial-gradient(ellipse, #253b4b 0%, #111c26 78%)',
        }}
      >
        {image ? (
          <div
            role="group"
            aria-label="Части тела персонажа"
            style={{
              position: 'relative',
              width: 'min(176px, 100%)',
              aspectRatio: '1',
            }}
          >
            <img
              alt="Предпросмотр персонажа"
              src={image}
              draggable={false}
              style={{
                display: 'block',
                width: '100%',
                height: '100%',
                objectFit: 'contain',
                imageRendering: 'pixelated',
                pointerEvents: 'none',
              }}
            />
            {zones
              .filter((region) => props.zones.includes(region.zone))
              .map((region) => {
                const { zone: id, x, y, width, height } = region;
                const selected = id === zone;
                return (
                  <button
                    key={`${id}-${x}`}
                    type="button"
                    aria-label={ZONE_NAMES[id]}
                    aria-pressed={selected}
                    title={ZONE_NAMES[id]}
                    onClick={() => onSelect(id)}
                    onMouseEnter={() => setHoveredZone(id)}
                    onMouseLeave={() => setHoveredZone('')}
                    style={{
                      position: 'absolute',
                      left: percent(x),
                      top: percent(y),
                      width: percent(width),
                      height: percent(height),
                      background: 'transparent',
                      padding: 0,
                      border: 0,
                      cursor: 'pointer',
                    }}
                  />
                );
              })}
            {zones
              .filter(
                (region) => region.zone === zone || region.zone === hoveredZone,
              )
              .map(({ zone: id, x, y, width, height }) => (
                <div
                  key={`${id}-${x}`}
                  aria-hidden
                  style={{
                    position: 'absolute',
                    inset: 0,
                    pointerEvents: 'none',
                    background: '#ff4343',
                    opacity: id === zone ? 0.48 : 0.26,
                    mask: `url("${image}") center / contain no-repeat`,
                    clipPath: `inset(${percent(y)} ${percent(32 - x - width)} ${percent(32 - y - height)} ${percent(x)})`,
                    imageRendering: 'pixelated',
                  }}
                />
              ))}
          </div>
        ) : (
          <Box color="label">Нет предпросмотра</Box>
        )}
      </Box>
      {image && (
        <Box color="label" textAlign="center" mt={0.5} aria-live="polite">
          {ZONE_NAMES[zone] || 'Нажмите на часть тела'}
        </Box>
      )}
    </>
  );
}
