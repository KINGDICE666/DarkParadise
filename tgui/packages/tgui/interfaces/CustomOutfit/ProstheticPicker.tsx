import { useState } from 'react';
import {
  Box,
  Button,
  DmIcon,
  Icon,
  Input,
  Modal,
  Section,
  Stack,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../../backend';
import { ZONE_NAMES } from './BodyPreview';

type ProstheticStatus = 'prosthetic' | 'augmented' | 'amputated';

export type ProstheticData = {
  prosthetic_models?: {
    name: string;
    desc: string;
    icon: string;
    zones: string[];
    states: string[];
  }[];
  prosthetic_zones?: Record<
    string,
    {
      icon_state: string;
      can_amputate: BooleanLike;
      company?: string;
      status?: ProstheticStatus;
    }
  >;
};

const statuses = [
  { id: 'prosthetic', label: 'Протез' },
  { id: 'augmented', label: 'Аугментация' },
  { id: 'amputated', label: 'Ампутация' },
] as const;

export function OutfitProstheticPicker(props: {
  zone: string;
  onClose: () => void;
}) {
  const { act, data } = useBackend<ProstheticData>();
  const { zone, onClose } = props;
  const zoneData = data.prosthetic_zones?.[zone];
  const [status, setStatus] = useState<ProstheticStatus>(
    zoneData?.status === 'augmented' ? 'augmented' : 'prosthetic',
  );
  const [company, setCompany] = useState(zoneData?.company || '');
  const [hoveredCompany, setHoveredCompany] = useState('');
  const [search, setSearch] = useState('');
  const amputating = status === 'amputated';
  const needle = search.trim().toLowerCase();
  const models = (data.prosthetic_models || [])
    .filter(
      (model) =>
        model.zones.includes(zone) &&
        !!zoneData &&
        model.states.includes(zoneData.icon_state),
    )
    .sort((a, b) => a.name.localeCompare(b.name));
  const results = models.filter((model) =>
    model.name.toLowerCase().includes(needle),
  );
  const preview =
    results.find((model) => model.name === hoveredCompany) ||
    models.find((model) => model.name === company) ||
    results[0];
  const canApply =
    !!zoneData &&
    (amputating
      ? !!zoneData.can_amputate
      : models.some((model) => model.name === company) &&
        (company !== zoneData.company || status !== zoneData.status));
  const apply = () => {
    act('add_augmentation', {
      zone,
      status,
      company: amputating ? null : company,
    });
    onClose();
  };

  return (
    <Modal onEscape={onClose}>
      <Box
        width="640px"
        style={{
          maxWidth: 'calc(100vw - 32px)',
          maxHeight: 'calc(100vh - 24px)',
          overflowY: 'auto',
        }}
      >
        <Section
          title={`Протезы и аугментации · ${ZONE_NAMES[zone] || zone}`}
          buttons={<Button icon="times" tooltip="Закрыть" onClick={onClose} />}
        >
          <Box mb={1}>
            {statuses
              .filter(({ id }) => id !== 'amputated' || zoneData?.can_amputate)
              .map(({ id, label }) => (
                <Button
                  key={id}
                  selected={id === status}
                  content={label}
                  onClick={() => setStatus(id)}
                />
              ))}
          </Box>
          {amputating ? (
            <Button.Confirm
              fluid
              icon="scissors"
              disabled={!canApply}
              content="Добавить ампутацию в черновик"
              confirmContent="Подтвердить ампутацию"
              onClick={apply}
            />
          ) : (
            <>
              <Input
                fluid
                autoFocus
                placeholder="Поиск по названию модели"
                value={search}
                onChange={setSearch}
              />
              <Stack mt={1} height="min(45vh, 310px)">
                <Stack.Item grow basis={0}>
                  <div
                    role="region"
                    aria-label="Модели протезов"
                    tabIndex={0}
                    style={{ height: '100%', overflowY: 'auto' }}
                  >
                    {results.length === 0 && (
                      <Box color="label">Подходящих моделей нет</Box>
                    )}
                    {results.map((model) => (
                      <div
                        key={model.name}
                        onMouseEnter={() => setHoveredCompany(model.name)}
                        onMouseLeave={() => setHoveredCompany('')}
                        onFocus={() => setHoveredCompany(model.name)}
                        onBlur={() => setHoveredCompany('')}
                      >
                        <Button
                          fluid
                          ellipsis
                          mb={0.25}
                          textAlign="left"
                          selected={model.name === company}
                          onClick={() => setCompany(model.name)}
                        >
                          {model.name}
                        </Button>
                      </div>
                    ))}
                  </div>
                </Stack.Item>
                <Stack.Item basis="220px">
                  <Section fill scrollable title="Предпросмотр">
                    {preview && zoneData && (
                      <Stack vertical>
                        <Stack.Item align="center">
                          <DmIcon
                            key={preview.name}
                            icon={preview.icon}
                            icon_state={zoneData.icon_state}
                            width="128px"
                            height="128px"
                            fallback={<Icon name="robot" size={3} />}
                            style={{ imageRendering: 'pixelated' }}
                          />
                        </Stack.Item>
                        <Stack.Item bold>{preview.name}</Stack.Item>
                        <Stack.Item>{preview.desc}</Stack.Item>
                      </Stack>
                    )}
                  </Section>
                </Stack.Item>
              </Stack>
              <Button
                fluid
                mt={1}
                color="good"
                icon="plus"
                disabled={!canApply}
                content="Добавить в черновик"
                onClick={apply}
              />
            </>
          )}
        </Section>
      </Box>
    </Modal>
  );
}
