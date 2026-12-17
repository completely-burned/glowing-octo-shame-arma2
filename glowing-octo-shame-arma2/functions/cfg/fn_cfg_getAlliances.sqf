/*
 * Баланс сторон.
 * TODO: Должен быть динамичным, с возможностью вкл/выключать стороны после старта.
 */

private ["_alliances","_alliance","_side","_arr0","_Groups","_param","_n0",
	"_count","_spectator","_sides_avail","_alliances_cfi",
	"_allDead","_cfgVeh","_obj","_str","_arr","_players_cfi","_players",
	"_problem0","_problem1","_n","_problems","_problems_num","_pve",
	"_sides","_sides_cfi","_superpowers_rating","_max","_min","_superpower",
	"_i","_i0","_i1","_pve_idx"
];

_Groups = _this select 0;
_alliances = _this select 1;
_param = _this select 2;
_pve = _this select 3;
if !(isMultiplayer) then {
	_pve = true;
};

_cfgVeh = LIB_cfgVeh;
_sides = [east,west,resistance];
_problems = [];
_problems_num = [];
_superpowers_rating = [];

// Поиск pve сторон.
if (_pve) then {
	_players_cfi = [0,0,0];

	// side игроков ожидающих возрождения == civilian. И countSide не работает.
	#ifdef __ARMA3__
		_arr = allDead;
		for "_i" from 0 to (count _arr -1) do {
			_obj = _arr select _i;
			_str = typeOf _obj;
			_n = getNumber(_cfgVeh >> _str >> "side");
			if (_n >= 0 && _n < 3) then {
				_count = _players_cfi select _n;
				_players_cfi set [_n, _count +1];
			};
		};
		diag_log format ["Log: [fn_cfg_getAlliances] allDead %1", _arr];
	#endif

	_players = playableUnits;
	for "_i" from 0 to (count _players -1) do {
		if !(isPlayer (_players select _i)) then {_players set [_i, objNull]};
	};
	_players = _players -[objNull];

	for "_i" from 0 to (count _sides -1) do {
		_n = _sides select _i countSide _players;
		_players_cfi set [_i, (_players_cfi select _i) +_n];
	};
};

// TODO: Нужно учитывать количество фракций стороны.
_sides_cfi = [[0,1,2], _Groups] call gosa_fnc_groups_get_cfi_side;
//_sides_cfi = [1,1,1];

// Рейтинг сторон.
for "_i0" from 0 to (count _sides -1) do {
	_max = 0;
	for "_i" from 0 to (count _sides -1) do {
		if (_sides_cfi select _i >= _max && _sides_cfi select _i > 0) then {
			if !(_i in _superpowers_rating) then {
				_max = _sides_cfi select _i;
				// _superpowers_rating
				_superpower = _i;
			};
		};
	};
	if !(isNil "_superpower") then {
		_superpowers_rating set [count _superpowers_rating,  _superpower];
		_superpower = nil;
	};
};
diag_log format ["Log: [fn_cfg_getAlliances] _superpowers_rating %1", _superpowers_rating];

_sides_avail = [];
for "_i" from 0 to (count _sides -1) do {
	if (_i in _superpowers_rating) then {
		#ifdef __ARMA3__
			_sides_avail pushBack (_sides select _i);
		#else
			_sides_avail set [count _sides_avail, _sides select _i];
		#endif
	};
};

_problems = [[east],[west],[resistance]];
switch (_param) do {
	case 112: {
		_problems = [[east,west],[resistance]];
	};
	case 121: {
		_problems = [[east,resistance],[west]];
	};
	case 122: {
		_problems = [[west,resistance],[east]];
	};
	case 1: {
		if (count _alliances > 0) then {
			_problems = [];
			{
				_side = _x;

				// группа, где сторона уже есть, или новая
				#ifdef __ARMA3__
					_n = _problems findIf { _side in _x };
					if (_n == -1) then {
						_problems pushBack [_side];
						_n = count _problems - 1;
					};
				#else
					_n = -1;
					for "_i" from 0 to (count _problems - 1) do {
						if (_side in (_problems select _i)) exitWith { _n = _i };
					};
					if (_n == -1) then {
						_problems set [count _problems, [_side]];
						_n = count _problems - 1;
					};
				#endif
				_arr = _problems select _n;

				// союзники — из всех альянсов, где есть эта сторона, — в её группу
				{
					_arr0 = _x select 1;
					if (_side in _arr0) then {
						{
							if !(_x in _arr) then {
								#ifdef __ARMA3__
									_arr pushBack _x;
								#else
									_arr set [count _arr, _x];
								#endif
							};
						} forEach _arr0;
					};
				} forEach _alliances;

				// убираем группы, поглощённые нашей (они могли содержать союзников)
				#ifdef __ARMA3__
					_problems = _problems select { _x isEqualTo _arr || { !(_x findIf { _x in _arr }) >= 0 } };
				#else
					// A2: то же самое вручную.
					_i1 = [];
					{
						if !(_x isEqualTo _arr || { !(_x findIf { _x in _arr }) >= 0 }) then {
							_i1 set [count _i1, _forEachIndex];
						};
					} forEach _problems;
					for "_i" from (count _i1 -1) to 0 step -1 do {
						_n = _i1 select _i;
						_problems set [_n, _problems select (count _problems -1)];
						_problems resize (count _problems -1);
					};
				#endif
			} forEach _sides;
		};
	};
	default {};
};

_pve_idx = -1;

if (_pve) then {
	// Если союзные стороны не обнаружены значит игроки еще не подключились или выбран режим наблюдателя.
	if ({_x > 0} count _players_cfi <= 0) then {
		diag_log format ["Log: [fn_cfg_getAlliances] _players_cfi %1, set random", _players_cfi];
		_players_cfi = [random 10,random 10,random 10];
	};

		// Сколько игроков в каждом альянсе.
		_alliances_cfi = [];
		for "_i" from 0 to (count _problems -1) do {
			_n = 0;
			{
				_n = _n + (_players_cfi select (_x call gosa_fnc_getSideNum));
			} forEach (_problems select _i);
			_alliances_cfi set [_i, _n];
		};

		_n0 = {_x > 0} count _alliances_cfi;

		// Есть ли альянсы без игроков.
		if (_n0 == count _alliances_cfi) then {
			// Все альянсы с игроками.

			// Альянсы с минимальным числом игроков — кандидаты в альянс для ботов.
			_n = _alliances_cfi select 0;
			for "_i" from 0 to (_n0 -1) do {
				if (_alliances_cfi select _i < _n) then {
					_n = _alliances_cfi select _i;
				};
			};
			_arr = [];
			for "_i" from 0 to (_n0 -1) do {
				if (_alliances_cfi select _i == _n) then {
					_arr set [count _arr, _i];
				};
			};

			// Один из минимальных случайно становится альянсом для ботов,
			// остальные сливаются в один альянс для игроков.
			_n = _arr select (floor random (count _arr));

			if (_n0 > 2) then {
				if (_n > 0) then {
					for "_i" from 1 to (count _alliances_cfi -1) do {
						if (_i != _n) then {
							_alliances_cfi set [0, (_alliances_cfi select 0) + (_alliances_cfi select _i)];
							_alliances_cfi set [_i, -1];
							_problems set [0, (_problems select 0) + (_problems select _i)];
							_problems select _i resize 0;
						};
					};
				}else{
					for "_i" from (count _alliances_cfi -1) to 2 step -1 do {
						_alliances_cfi set [1, (_alliances_cfi select 1) + (_alliances_cfi select _i)];
						_alliances_cfi set [_i, -1];
						_problems set [1, (_problems select 1) + (_problems select _i)];
						_problems select _i resize 0;
					};
				};

				_alliances_cfi = _alliances_cfi -[-1];
				_problems = _problems -[[]];

				// После слияния альянс игроков всегда строго больше альянса ботов.
				if ((_alliances_cfi select 0) > (_alliances_cfi select 1)) then {
					_pve_idx = 0;
				}else{
					_pve_idx = 1;
				};
			}else{
				// два альянса, слияние не требуется.
				// Индекс альянса игроков: больший счетчик, при равенстве случайно.
				if (count _alliances_cfi < 2) then {
					// единственный альянс, игроки только в нем.
					_pve_idx = 0;
				}else{
					if ((_alliances_cfi select 0) > (_alliances_cfi select 1)) then {
						_pve_idx = 0;
					}else{
						if ((_alliances_cfi select 0) < (_alliances_cfi select 1)) then {
							_pve_idx = 1;
						}else{
							_pve_idx = floor random 2;
						};
					};
				};
			};
		}else{
			// Есть альянсы без игроков: альянсы с игроками сливаются в один,
			// альянсы без игроков — в другой.

			_arr = [];  // индексы альянсов с игроками
			_arr0 = []; // индексы альянсов без игроков
			for "_i" from 0 to (count _alliances_cfi -1) do {
				if (_alliances_cfi select _i > 0) then {
					_arr set [count _arr, _i];
				}else{
					_arr0 set [count _arr0, _i];
				};
			};

			// Слияние альянсов с игроками в первый из них.
			_i1 = _arr select 0;
			{
				if (_x != _i1) then {
					_alliances_cfi set [_i1, (_alliances_cfi select _i1) + (_alliances_cfi select _x)];
					_alliances_cfi set [_x, -1];
					_problems set [_i1, (_problems select _i1) + (_problems select _x)];
					_problems select _x resize 0;
				};
			} forEach _arr;

			// Слияние альянсов ботов в первый пустой.
			_i1 = _arr0 select 0;
			{
				if (_x != _i1) then {
					_alliances_cfi set [_i1, (_alliances_cfi select _i1) + (_alliances_cfi select _x)];
					_alliances_cfi set [_x, -1];
					_problems set [_i1, (_problems select _i1) + (_problems select _x)];
					_problems select _x resize 0;
				};
			} forEach _arr0;

			// Убираем слитые альянсы.
			_alliances_cfi = _alliances_cfi -[-1];
			_problems = _problems -[[]];

			// Индекс альянса игроков: у него счетчик больше нуля,
			// у альянса ботов — ровно ноль, так что сравнения достаточно.
			if ((_alliances_cfi select 0) > (_alliances_cfi select 1)) then {
				_pve_idx = 0;
			}else{
				_pve_idx = 1;
			};
		};
};

/*
// Убрать недоступные стороны
for "_i" from 0 to (count _problems -1) step -1 do {
	_arr = _problems select _i;
	for "_i0" from 0 to (count _arr -1) step -1 do {
		if !(_arr select _i0 in _sides_avail) then {
			diag_log format ["Log: [fn_cfg_getAlliances] Сторона недоступна", _arr select _i0];
			_arr resize _i0;
		};
	};
	if (count _arr <= 0) then {
		_problems resize _i;
	};
};
*/

// Числовые: копируем вложенные массивы отдельно,
// иначе конвертация мутирует и _problems (копия верхнего уровня делит ссылки).
_problems_num = [];
for "_i" from 0 to (count _problems -1) do {
	_arr = (_problems select _i) + []; // копия вложенного массива
	for "_i0" from 0 to (count _arr -1) do {
		_arr set [_i0, _arr select _i0 call gosa_fnc_getSideNum];
	};
	_problems_num set [_i, _arr];
};

_arr = [_sides, _sides_cfi, _superpowers_rating, [_problems, _problems_num], _pve_idx];
diag_log format ["Log: [fn_cfg_getAlliances] %1", _arr];

_arr;
