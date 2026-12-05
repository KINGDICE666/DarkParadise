import { sortBy } from 'es-toolkit';
import { type ReactNode, useState } from 'react';
import {
  Box,
  Button,
  Divider,
  Input,
  LabeledList,
  Section,
  Stack,
  Tabs,
} from 'tgui-core/components';

const diffMap = {
  0: {
    icon: 'times-circle',
    color: 'bad',
  },
  1: {
    icon: 'stop-circle',
    color: null,
  },
  2: {
    icon: 'check-circle',
    color: 'good',
  },
};
export type Access = {
  name: string;
  desc: string;
  accesses: Access[];
  regid: number;
  ref: number;
};

type AccessListProps = Partial<{
  sectionButtons?: ReactNode[];
  usedByRcd: boolean;
  rcdButtons?: ReactNode[];
  accesses: Access[];
  title: string;
  searchable: boolean;
  selectedList: number[];
  grantableList: number[];
  grantAll: () => void;
  denyAll: () => void;
  accessMod: (n: number) => void;
  grantDep: (n: number) => void;
  denyDep: (n: number) => void;
}>;

export const AccessList = (props: AccessListProps) => {
  const {
    sectionButtons = null,
    usedByRcd,
    rcdButtons,
    accesses = [],
    title = 'Access',
    searchable,
    selectedList = [],
    grantableList = [],
    accessMod,
    grantAll,
    denyAll,
    grantDep,
    denyDep,
  } = props;
  const [selectedAccessName, setSelectedAccessName] = useState(
    accesses[0]?.name,
  );
  const [search, setSearch] = useState('');
  const selectedAccess =
    accesses.find((access) => access.name === selectedAccessName) ||
    accesses[0];
  const needle = search.trim().toLowerCase();
  const selectedAccessEntries = sortBy<Access>(
    (selectedAccess?.accesses || []).filter(
      (entry) =>
        !searchable ||
        entry.desc.toLowerCase().includes(needle) ||
        String(entry.ref) === needle,
    ),
    [(entry) => entry.desc],
  );

  const checkAccessIcon = (accesses: Access[]) => {
    let oneAccess = false;
    let oneInaccess = false;
    for (const element of accesses) {
      if (selectedList?.includes(element.ref)) {
        oneAccess = true;
      } else {
        oneInaccess = true;
      }
    }
    if (!oneAccess && oneInaccess) {
      return 0;
    } else if (oneAccess && oneInaccess) {
      return 1;
    } else {
      return 2;
    }
  };

  return (
    <Section
      fill
      scrollable
      title={title}
      buttons={
        <>
          <Button icon="check-double" color="good" onClick={() => grantAll?.()}>
            Выбрать всё
          </Button>
          <Button icon="undo" color="bad" onClick={() => denyAll?.()}>
            Убрать всё
          </Button>
          {sectionButtons}
        </>
      }
    >
      <Stack>
        <Stack.Item grow basis="25%">
          <Tabs vertical>
            {accesses.map((access) => {
              const entries = access.accesses || [];
              const icon = diffMap[checkAccessIcon(entries)].icon;
              const color = diffMap[checkAccessIcon(entries)].color;
              return (
                !!entries.length && (
                  <Tabs.Tab
                    key={access.name}
                    color={color}
                    icon={icon}
                    selected={access.name === selectedAccess?.name}
                    onClick={() => {
                      setSelectedAccessName(access.name);
                      setSearch('');
                    }}
                  >
                    {access.name}
                  </Tabs.Tab>
                )
              );
            })}
          </Tabs>
        </Stack.Item>
        <Stack.Item>
          <Divider vertical />
        </Stack.Item>
        <Stack.Item grow basis="80%">
          {searchable && (
            <Input
              fluid
              mb={1}
              placeholder="Поиск в разделе по названию или коду"
              value={search}
              onChange={setSearch}
            />
          )}
          {!!selectedAccess && (
            <Stack mb={1}>
              <Stack.Item grow>
                <Button
                  fluid
                  icon="check"
                  color="good"
                  onClick={() => grantDep?.(selectedAccess.regid)}
                >
                  Выбрать всё в отделе
                </Button>
              </Stack.Item>
              <Stack.Item grow>
                <Button
                  fluid
                  icon="times"
                  color="bad"
                  onClick={() => denyDep?.(selectedAccess.regid)}
                >
                  Убрать всё в отделе
                </Button>
              </Stack.Item>
            </Stack>
          )}
          {!!usedByRcd && (
            <Box my={1.5}>
              <LabeledList>
                <LabeledList.Item label="Требуется">
                  {rcdButtons}
                </LabeledList.Item>
              </LabeledList>
            </Box>
          )}
          {searchable && needle && !selectedAccessEntries.length && (
            <Box color="label">Доступы не найдены</Box>
          )}
          {selectedAccessEntries.map((entry) => (
            <Button.Checkbox
              fluid
              key={entry.ref}
              disabled={
                grantableList?.length > 0 &&
                !grantableList.includes(entry.ref) &&
                !selectedList?.includes(entry.ref)
              }
              checked={selectedList?.includes(entry.ref)}
              onClick={() => accessMod?.(entry.ref)}
            >
              {entry.desc}
            </Button.Checkbox>
          ))}
        </Stack.Item>
      </Stack>
    </Section>
  );
};
