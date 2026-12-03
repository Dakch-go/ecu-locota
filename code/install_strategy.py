"""Жобалау үлгісі: Strategy (Стратегия).

Мәселе: көліктегі ЭБА-лар әртүрлі. Мультимедиа блогында (IVI) жадта екі слот
(A/B) бар, сондықтан пакетті белсенді емес слотқа жазып, сәтсіз болса жай ғана
ескі слотта қалуға болады. Ал аспаптар панелі (CLUSTER) сияқты шағын блоктарда
бір ғана слот бар: алдымен резервтік көшірме жасап, қате болса соны қалпына
келтіру керек.

Шешім: орнату алгоритмі InstallStrategy интерфейсіне шығарылады. VehicleAgent
(контекст) нақты стратегияны білмейді, тек интерфейсті шақырады. Жаңа блок түрі
пайда болса, агентті өзгертпей, жаңа стратегия класы қосылады (Open/Closed).

Бұл файл — класс қаңқасы (02-class диаграммасына сәйкес). Толық жұмыс істейтін
A/B логикасы: src/agent/vehicle_agent.py.
"""
from __future__ import annotations

import shutil
from abc import ABC, abstractmethod
from dataclasses import dataclass
from pathlib import Path


@dataclass
class Package:
    """Тексерілген (қолтаңбасы мен хэші дұрыс) жергіліктендіру пакеті."""
    package_version: str
    lang: str
    data: bytes


class InstallStrategy(ABC):
    """Орнату стратегиясының интерфейсі."""

    @abstractmethod
    def prepare(self, pkg: Package) -> None:
        """Орнатуға дайындық: слотты тазалау немесе резервтік көшірме жасау."""

    @abstractmethod
    def write(self, data: bytes) -> None:
        """Пакет мазмұнын жадқа жазу."""

    @abstractmethod
    def self_test(self) -> bool:
        """Орнатудан кейінгі өзін-өзі тексеру (ресурстар жүктеле ме)."""

    @abstractmethod
    def activate(self) -> None:
        """Жаңа нұсқаны белсенді ету."""

    @abstractmethod
    def rollback(self) -> None:
        """Сәтсіз орнатудан кейін алдыңғы күйге қайту."""


class ABSlotInstall(InstallStrategy):
    """Екі слотты блоктар (IVI): белсенді емес слотқа жазып, кейін ауыстыру."""

    def __init__(self, root: Path, active_slot: str = "A"):
        self.root = root
        self.active_slot = active_slot
        self.inactive_slot = "B" if active_slot == "A" else "A"

    def _slot(self, name: str) -> Path:
        return self.root / f"slot_{name}"

    def prepare(self, pkg: Package) -> None:
        shutil.rmtree(self._slot(self.inactive_slot), ignore_errors=True)
        self._slot(self.inactive_slot).mkdir(parents=True)

    def write(self, data: bytes) -> None:
        (self._slot(self.inactive_slot) / "package.lpk").write_bytes(data)

    def self_test(self) -> bool:
        return (self._slot(self.inactive_slot) / "package.lpk").stat().st_size > 0

    def activate(self) -> None:
        self.active_slot, self.inactive_slot = self.inactive_slot, self.active_slot

    def rollback(self) -> None:
        # белсенді слот өзгермеген — тек дайындалған слотты тазалаймыз
        shutil.rmtree(self._slot(self.inactive_slot), ignore_errors=True)


class BackupRestoreInstall(InstallStrategy):
    """Бір слотты блоктар (CLUSTER): резервтік көшірме → жазу → қате болса қалпына келтіру."""

    def __init__(self, root: Path):
        self.current = root / "current"
        self.backup_path = root / "backup"

    def prepare(self, pkg: Package) -> None:
        shutil.rmtree(self.backup_path, ignore_errors=True)
        if self.current.exists():
            shutil.copytree(self.current, self.backup_path)
        self.current.mkdir(parents=True, exist_ok=True)

    def write(self, data: bytes) -> None:
        (self.current / "package.lpk").write_bytes(data)

    def self_test(self) -> bool:
        return (self.current / "package.lpk").exists()

    def activate(self) -> None:
        shutil.rmtree(self.backup_path, ignore_errors=True)

    def rollback(self) -> None:
        shutil.rmtree(self.current, ignore_errors=True)
        if self.backup_path.exists():
            shutil.copytree(self.backup_path, self.current)


def strategy_for(ecu_type: str, root: Path) -> InstallStrategy:
    """ЭБА түріне қарай стратегияны таңдау (Ecu.install_strategy())."""
    return ABSlotInstall(root) if ecu_type == "IVI" else BackupRestoreInstall(root)


class VehicleAgent:
    """Контекст: орнату алгоритмінің ішкі жайын білмейді, тек стратегияны шақырады."""

    def __init__(self, strategy: InstallStrategy):
        self.strategy = strategy

    def set_strategy(self, strategy: InstallStrategy) -> None:
        self.strategy = strategy

    def install(self, pkg: Package) -> str:
        self.strategy.prepare(pkg)
        self.strategy.write(pkg.data)
        if not self.strategy.self_test():
            self.strategy.rollback()
            return "rolled_back"
        self.strategy.activate()
        return "installed"


if __name__ == "__main__":
    import tempfile

    with tempfile.TemporaryDirectory() as tmp:
        pkg = Package("2.4.0-kk.1", "kk", b"strings")
        for ecu_type in ("IVI", "CLUSTER"):
            agent = VehicleAgent(strategy_for(ecu_type, Path(tmp) / ecu_type))
            print(ecu_type, type(agent.strategy).__name__, "→", agent.install(pkg))
